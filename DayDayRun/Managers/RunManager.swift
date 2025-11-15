//
//  RunManager.swift
//  DayDayRun
//
//  跑步管理器 - 协调各个功能模块
//

import Foundation
import Combine
import UIKit

class RunManager: NSObject, ObservableObject {
    @Published var state: RunState = .notStarted
    @Published var elapsedTime: TimeInterval = 0
    @Published var distance: Double = 0 // 单位：公里
    @Published var pace: Double = 0 // 单位：分钟/公里
    @Published var cadence: Int = 0 // 当前步频（步/分钟）
    @Published var locationCoordinates: [LocationCoordinate] = [] // GPS轨迹点
    @Published var countdownNumber: Int = 3 // 倒数数字
    @Published var locationPermissionDenied: Bool = false // GPS权限被拒绝
    @Published var locationServicesDisabled: Bool = false // 位置服务未开启
    
    private var timer: Timer?
    private var autoSaveTimer: Timer? // 自动保存定时器
    private var startTime: Date?
    private var pausedTime: TimeInterval = 0 // 累积的暂停时间
    private var pauseStartTime: Date? // 当前暂停开始的时间
    private var cadenceSum: Int = 0 // 步频累积值（用于计算平均值）
    private var cadenceCount: Int = 0 // 步频更新次数（用于计算平均值）
    
    // 各个功能管理器
    private let locationTracker: LocationTracker
    private let voiceAnnouncementManager: VoiceAnnouncementManager
    private let hapticFeedbackManager: HapticFeedbackManager
    private let countdownManager: CountdownManager
    private let cadenceTracker: CadenceTracker
    private let statePersistence: RunStatePersistence // 状态持久化管理器
    
    var settingsStore: SettingsStore? // 设置存储，由外部注入
    
    
    override init() {
        // 初始化各个管理器
        hapticFeedbackManager = HapticFeedbackManager()
        voiceAnnouncementManager = VoiceAnnouncementManager(hapticFeedback: hapticFeedbackManager)
        locationTracker = LocationTracker()
        countdownManager = CountdownManager()
        cadenceTracker = CadenceTracker()
        statePersistence = RunStatePersistence()
        
        super.init()
        
        // 设置代理
        locationTracker.delegate = self
        voiceAnnouncementManager.delegate = self
        countdownManager.delegate = self
        cadenceTracker.delegate = self
        
        // 监听应用进入后台和回到前台的通知
        setupBackgroundNotifications()
        
        // 监听应用即将终止的通知（用于紧急保存）
        setupTerminationNotifications()
    }
    
    private func setupBackgroundNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }
    
    private func setupTerminationNotifications() {
        // 监听应用即将终止的通知
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationWillTerminate),
            name: UIApplication.willTerminateNotification,
            object: nil
        )
    }
    
    @objc private func applicationWillTerminate() {
        // 应用即将终止时，紧急保存当前状态
        if state == .running || state == .paused {
            saveCurrentState()
        }
    }
    
    /// 保存当前跑步状态
    private func saveCurrentState() {
        statePersistence.saveRunState(
            startTime: startTime,
            pausedTime: pausedTime,
            pauseStartTime: pauseStartTime,
            distance: distance,
            locationCoordinates: locationCoordinates,
            cadenceSum: cadenceSum,
            cadenceCount: cadenceCount,
            state: state
        )
    }
    
    @objc private func applicationDidEnterBackground() {
        // 应用进入后台时，如果正在跑步，暂停GPS更新（因为allowsBackgroundLocationUpdates = false）
        // 但保持计时器运行，这样时间仍然准确
        if state == .running {
            locationTracker.stopTracking()
            cadenceTracker.stopTracking()
        }
        
        // 进入后台时保存状态
        if state == .running || state == .paused {
            saveCurrentState()
        }
    }
    
    @objc private func applicationWillEnterForeground() {
        // 应用回到前台时，如果正在跑步，恢复GPS更新
        if state == .running {
            locationTracker.startTracking()
            cadenceTracker.startTracking()
        }
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    func startRun() {
        // 防止重复调用
        guard state == .notStarted else { return }
        
        // 根据设置决定是否倒计时
        if let settings = settingsStore?.settings, settings.enableCountdown {
            // 开始倒数
            state = .countdown
            countdownManager.startCountdown()
        } else {
            // 直接开始跑步，不倒数
            startActualRun()
        }
    }
    
    private func startActualRun() {
        state = .running
        startTime = Date()
        pausedTime = 0
        pauseStartTime = nil
        locationCoordinates = []
        cadence = 0
        cadenceSum = 0
        cadenceCount = 0
        
        // 重置各个管理器
        locationTracker.reset()
        voiceAnnouncementManager.reset()
        cadenceTracker.reset()
        
        // 设置GPS采样间隔（从设置中读取）
        if let settings = settingsStore?.settings {
            locationTracker.setSamplingInterval(settings.gpsSamplingInterval)
            
            // 如果启用模拟模式，设置模拟场景
            if settings.enableSimulationMode {
                if let scenario = TestScenario(rawValue: settings.testScenario) {
                    locationTracker.enableSimulationMode(scenario: scenario)
                }
            } else {
                locationTracker.disableSimulationMode()
            }
        }
        
        // 开始位置跟踪
        locationTracker.startTracking()
        
        // 开始步频追踪
        cadenceTracker.startTracking()
        
        // 开始计时器
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.updateMetrics()
        }
        // 将Timer添加到common RunLoop模式，确保在滚动等情况下也能正常工作
        RunLoop.current.add(timer!, forMode: .common)
        
        // 启动自动保存定时器（每30秒保存一次）
        startAutoSave()
    }
    
    private func startAutoSave() {
        // 停止之前的自动保存定时器
        autoSaveTimer?.invalidate()
        
        // 创建新的自动保存定时器
        autoSaveTimer = Timer.scheduledTimer(withTimeInterval: statePersistence.autoSaveInterval, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            // 只在跑步或暂停状态下保存
            if self.state == .running || self.state == .paused {
                self.saveCurrentState()
            }
        }
        if let autoSaveTimer = autoSaveTimer {
            RunLoop.current.add(autoSaveTimer, forMode: .common)
        }
    }
    
    private func stopAutoSave() {
        autoSaveTimer?.invalidate()
        autoSaveTimer = nil
    }
    
    func pauseRun() {
        // 防止重复调用
        guard state == .running else { return }
        
        state = .paused
        timer?.invalidate()
        timer = nil
        // 停止位置更新
        locationTracker.stopTracking()
        // 停止步频追踪
        cadenceTracker.stopTracking()
        // 记录暂停开始的时间
        pauseStartTime = Date()
        
        // 语音提示和震动
        if let settings = settingsStore?.settings, settings.enableVoiceAnnouncement {
            voiceAnnouncementManager.speak("跑步已暂停")
        }
        hapticFeedbackManager.vibrate()
    }
    
    func resumeRun() {
        // 防止重复调用
        guard state == .paused else { return }
        
        state = .running
        // 累积暂停时间
        if let pauseStartTime = pauseStartTime {
            let pauseDuration = Date().timeIntervalSince(pauseStartTime)
            pausedTime += pauseDuration
            self.pauseStartTime = nil
        }
        
        // 恢复后，重置播报基准点（避免恢复后立即播报）
        // 注意：这里重置后，下次播报会按照新的间隔重新计算
        voiceAnnouncementManager.reset()
        
        // 恢复位置更新
        locationTracker.startTracking()
        
        // 恢复步频追踪
        cadenceTracker.startTracking()
        
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.updateMetrics()
        }
        // 将Timer添加到common RunLoop模式，确保在滚动等情况下也能正常工作
        RunLoop.current.add(timer!, forMode: .common)
        
        // 语音提示和震动
        if let settings = settingsStore?.settings, settings.enableVoiceAnnouncement {
            voiceAnnouncementManager.speak("跑步继续")
        }
        hapticFeedbackManager.vibrate()
    }
    
    func endRun() {
        state = .finished
        timer?.invalidate()
        timer = nil
        // 停止自动保存
        stopAutoSave()
        // 停止位置更新
        locationTracker.stopTracking()
        // 停止步频追踪
        cadenceTracker.stopTracking()
        // 清除未完成的跑步状态
        statePersistence.clearIncompleteRunState()
    }
    
    func reset() {
        state = .notStarted
        elapsedTime = 0
        distance = 0
        pace = 0
        cadence = 0
        countdownNumber = 3
        startTime = nil
        pausedTime = 0
        pauseStartTime = nil
        locationCoordinates = []
        locationPermissionDenied = false
        locationServicesDisabled = false
        cadenceSum = 0
        cadenceCount = 0
        
        timer?.invalidate()
        timer = nil
        stopAutoSave()
        
        // 清除未完成的跑步状态
        statePersistence.clearIncompleteRunState()
        
        // 重置各个管理器
        countdownManager.cancel()
        locationTracker.reset()
        voiceAnnouncementManager.reset()
        cadenceTracker.reset()
    }
    
    // MARK: - 恢复跑步状态
    
    /// 检查是否有未完成的跑步
    func hasIncompleteRun() -> Bool {
        return statePersistence.hasIncompleteRun()
    }
    
    /// 恢复未完成的跑步
    func restoreIncompleteRun() -> Bool {
        guard let savedState = statePersistence.loadIncompleteRunState() else {
            return false
        }
        
        // 恢复状态
        self.startTime = savedState.startTime
        self.pausedTime = savedState.pausedTime
        
        // 如果之前是暂停状态，需要计算暂停时长
        if let pauseStartTime = savedState.pauseStartTime {
            let pauseDuration = Date().timeIntervalSince(pauseStartTime)
            self.pausedTime += pauseDuration
            self.pauseStartTime = nil // 恢复后清除暂停开始时间
        } else {
            self.pauseStartTime = nil
        }
        
        self.distance = savedState.distance
        self.locationCoordinates = savedState.locationCoordinates
        self.cadenceSum = savedState.cadenceSum
        self.cadenceCount = savedState.cadenceCount
        
        // 恢复跑步状态
        if savedState.state == "running" {
            self.state = .running
            // 恢复GPS和步频追踪
            if let settings = settingsStore?.settings {
                locationTracker.setSamplingInterval(settings.gpsSamplingInterval)
            }
            locationTracker.startTracking()
            cadenceTracker.startTracking()
            
            // 重新启动计时器
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                self?.updateMetrics()
            }
            RunLoop.current.add(timer!, forMode: .common)
            
            // 启动自动保存
            startAutoSave()
        } else if savedState.state == "paused" {
            self.state = .paused
            // 暂停状态不需要启动GPS和步频追踪
        }
        
        // 立即更新一次指标
        updateMetrics()
        
        return true
    }
    
    private func updateMetrics() {
        guard let startTime = startTime else { return }
        
        let currentTime = Date()
        let calculatedTime = currentTime.timeIntervalSince(startTime) - pausedTime
        // 确保时间不为负数
        elapsedTime = max(0, calculatedTime)
        
        // 如果使用GPS，距离由GPS计算；否则使用模拟数据
        if locationCoordinates.isEmpty {
            // 计算距离（模拟）
            let calculatedDistance = 3.3 * elapsedTime / 1000.0 // 转换为公里
            // 确保距离不为负数
            distance = max(0, calculatedDistance)
        }
        // 如果使用GPS，distance会在locationTracker中更新，但也要确保不为负
        distance = max(0, distance)
        
        // 计算配速（分钟/公里）
        // 配速 = 总时间（分钟）/ 总距离（公里）
        // 设置最小距离阈值（10米），避免距离太小时配速异常
        let minDistanceForPace: Double = 0.01 // 0.01公里 = 10米
        if distance >= minDistanceForPace && elapsedTime > 0 {
            pace = (elapsedTime / 60.0) / distance
            // 确保配速不为负数
            pace = max(0, pace)
        } else {
            pace = 0
        }
        
        // 只在跑步状态下检查语音播报（暂停时不播报）
        if state == .running {
        voiceAnnouncementManager.checkAndAnnounce()
        }
    }
    
    // MARK: - 格式化方法（直接使用RunMetricsFormatter）
    
    func formattedTime(_ time: TimeInterval) -> String {
        RunMetricsFormatter.formattedTime(time)
    }
    
    func formattedDistance(_ distance: Double) -> String {
        RunMetricsFormatter.formattedDistance(distance)
    }
    
    func formattedPace(_ pace: Double) -> String {
        RunMetricsFormatter.formattedPace(pace)
    }
}

// MARK: - LocationTrackerDelegate

extension RunManager: LocationTrackerDelegate {
    func locationTrackerDidUpdateDistance(_ distance: Double) {
        // 确保距离增量不为负数，只累加正数
        let safeDistance = max(0, distance)
        self.distance += safeDistance
        // 确保总距离不为负数
        self.distance = max(0, self.distance)
    }
    
    func locationTrackerDidUpdateCoordinate(_ coordinate: LocationCoordinate) {
        locationCoordinates.append(coordinate)
    }
    
    func locationTrackerDidChangePermission(denied: Bool, servicesDisabled: Bool) {
        locationPermissionDenied = denied
        locationServicesDisabled = servicesDisabled
    }
    
    func locationTrackerDidDetectWeakSignal() {
        // GPS信号弱，进行语音提示
        // 只在跑步状态下提示，且需要有实际运动（距离>0）
        guard state == .running, distance > 0 else { return }
        
        if let settings = settingsStore?.settings, settings.enableVoiceAnnouncement {
            voiceAnnouncementManager.speak("GPS信号弱，定位可能不准确")
        }
    }
}

// MARK: - VoiceAnnouncementDelegate

extension RunManager: VoiceAnnouncementDelegate {
    func shouldAnnounceTime() -> Bool {
        return settingsStore?.settings.enableVoiceAnnouncement ?? false
    }
    
    func shouldAnnounceDistance() -> Bool {
        return settingsStore?.settings.enableVoiceAnnouncement ?? false
    }
    
    func getElapsedTime() -> TimeInterval {
        return elapsedTime
    }
    
    func getDistance() -> Double {
        return distance
    }
    
    func getTimeInterval() -> Int {
        return settingsStore?.settings.timeInterval ?? 30
    }
    
    func getDistanceInterval() -> Double {
        return settingsStore?.settings.distanceInterval ?? 1.0
    }
}

// MARK: - CountdownManagerDelegate

extension RunManager: CountdownManagerDelegate {
    func countdownDidUpdate(_ number: Int) {
        countdownNumber = number
    }
    
    func countdownDidFinish() {
        startActualRun()
    }
    
    func shouldSpeak(_ text: String) {
        if let settings = settingsStore?.settings, settings.enableVoiceAnnouncement {
            voiceAnnouncementManager.speak(text)
        }
    }
    
    func shouldVibrate() {
        hapticFeedbackManager.vibrate()
    }
}

// MARK: - CadenceTrackerDelegate

extension RunManager: CadenceTrackerDelegate {
    func cadenceTrackerDidUpdate(_ cadence: Int) {
        // 确保步频不为负数
        self.cadence = max(0, cadence)
        // 累积步频值用于计算平均值（只在跑步状态下累积，且需要有实际移动）
        if state == .running && self.cadence > 0 && distance > 0 {
            cadenceSum += self.cadence
            cadenceCount += 1
        }
    }
    
    func cadenceTrackerShouldTrack() -> Bool {
        // 只有在跑步状态且有实际移动（距离>0）时才追踪步频
        // 这样可以避免静止时误判
        return state == .running && distance > 0.001 // 至少移动1米
    }
    
    // 计算平均步频（用于保存记录）
    var averageCadence: Int {
        guard cadenceCount > 0 else {
            return 0
        }
        let average = cadenceSum / cadenceCount
        // 确保平均步频不为负数
        return max(0, average)
    }
}
