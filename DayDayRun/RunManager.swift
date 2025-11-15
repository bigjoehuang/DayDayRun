//
//  RunManager.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import Foundation
import Combine
import CoreLocation
import AVFoundation
import AVFAudio
import UIKit

enum RunState {
    case notStarted
    case countdown // 倒数状态
    case running
    case paused
    case finished
}

class RunManager: NSObject, ObservableObject, CLLocationManagerDelegate, AVSpeechSynthesizerDelegate {
    @Published var state: RunState = .notStarted
    @Published var elapsedTime: TimeInterval = 0
    @Published var distance: Double = 0 // 单位：公里
    @Published var pace: Double = 0 // 单位：分钟/公里
    @Published var locationCoordinates: [LocationCoordinate] = [] // GPS轨迹点
    @Published var countdownNumber: Int = 3 // 倒数数字
    @Published var locationPermissionDenied: Bool = false // GPS权限被拒绝
    @Published var locationServicesDisabled: Bool = false // 位置服务未开启
    
    private var timer: Timer?
    private var startTime: Date?
    private var pausedTime: TimeInterval = 0 // 累积的暂停时间
    private var pauseStartTime: Date? // 当前暂停开始的时间
    
    private let locationManager = CLLocationManager()
    private var lastLocation: CLLocation?
    
    // 语音播报（延迟初始化，避免启动时阻塞）
    private lazy var speechSynthesizer: AVSpeechSynthesizer = {
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.delegate = self
        return synthesizer
    }()
    private var lastAnnouncedTime: TimeInterval = 0 // 上次播报的时间点（秒）
    private var lastAnnouncedDistance: Double = 0 // 上次播报的距离点（公里）
    private var interruptedUtterance: AVSpeechUtterance? // 被中断的播报内容
    var settingsStore: SettingsStore? // 设置存储，由外部注入
    
    // 震动反馈（延迟初始化）
    private lazy var impactFeedback: UIImpactFeedbackGenerator = {
        let feedback = UIImpactFeedbackGenerator(style: .heavy)
        feedback.prepare()
        return feedback
    }()
    
    // 倒数
    private var countdownTimer: Timer?
    
    override init() {
        super.init()
        setupLocationManager()
        // 延迟初始化音频会话，避免启动时阻塞（延迟更长时间）
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.setupAudioSession()
        }
        // 监听应用进入后台和回到前台的通知
        setupBackgroundNotifications()
        // 监听音频中断事件
        setupAudioInterruptionNotifications()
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
    
    @objc private func applicationDidEnterBackground() {
        // 应用进入后台时，如果正在跑步，暂停GPS更新（因为allowsBackgroundLocationUpdates = false）
        // 但保持计时器运行，这样时间仍然准确
        if state == .running {
            // 注意：这里不改变state，只是停止GPS更新
            // 因为如果改变state为paused，用户会看到暂停状态，但实际上时间还在继续
            locationManager.stopUpdatingLocation()
        }
    }
    
    @objc private func applicationWillEnterForeground() {
        // 应用回到前台时，如果正在跑步，恢复GPS更新
        if state == .running {
            locationManager.startUpdatingLocation()
        }
    }
    
    private func setupAudioInterruptionNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAudioInterruption),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
    }
    
    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }
        
        switch type {
        case .began:
            // 音频中断开始（如电话、通知等）
            if speechSynthesizer.isSpeaking {
                // 保存当前正在播报的内容，以便恢复
                // 注意：AVSpeechSynthesizer没有直接获取当前utterance的方法
                // 我们通过delegate方法来处理
            }
        case .ended:
            // 音频中断结束
            if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume) {
                    // 如果应该恢复，重新播报被中断的内容
                    if let utterance = interruptedUtterance {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                            self?.speechSynthesizer.speak(utterance)
                            self?.interruptedUtterance = nil
                        }
                    }
                }
            }
        @unknown default:
            break
        }
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    private func setupAudioSession() {
        do {
            // 配置音频会话，允许语音播报与音乐/其他音频混合播放
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers, .duckOthers])
            try audioSession.setActive(true)
        } catch {
            print("音频会话配置失败: \(error.localizedDescription)")
        }
    }
    
    private func setupLocationManager() {
        // 延迟设置delegate，避免启动时初始化位置服务
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = 5 // 每5米更新一次位置
        locationManager.allowsBackgroundLocationUpdates = false
        locationManager.pausesLocationUpdatesAutomatically = false
        // delegate在需要时再设置（在startRun时）
    }
    
    func startRun() {
        // 防止重复调用
        guard state == .notStarted else { return }
        
        // 设置delegate（延迟到需要时，避免启动时初始化位置服务）
        if locationManager.delegate == nil {
            locationManager.delegate = self
        }
        
        // 请求位置权限
        requestLocationPermission()
        
        // 根据设置决定是否倒计时
        if let settings = settingsStore?.settings, settings.enableCountdown {
            // 开始倒数
            startCountdown()
        } else {
            // 直接开始跑步，不倒数
            startActualRun()
        }
    }
    
    private func startCountdown() {
        state = .countdown
        countdownNumber = 3 // 从3开始显示
        
        // 如果开启语音播报，立即播报"3"
        if let settings = settingsStore?.settings, settings.enableVoiceAnnouncement {
            speak("3")
        }
        
        // 每秒倒数一次，严格按照每秒触发
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            
            self.countdownNumber -= 1
            
            if self.countdownNumber == 2 {
                // 显示"2"，如果开启语音播报，播报"2"
                if let settings = self.settingsStore?.settings, settings.enableVoiceAnnouncement {
                    self.speak("2")
                }
            } else if self.countdownNumber == 1 {
                // 显示"1"，如果开启语音播报，播报"1"
                if let settings = self.settingsStore?.settings, settings.enableVoiceAnnouncement {
                    self.speak("1")
                }
            } else if self.countdownNumber == 0 {
                // 显示"0"（瞬间），如果开启语音播报，播报"开始"并震动
                if let settings = self.settingsStore?.settings, settings.enableVoiceAnnouncement {
                    self.speak("开始")
                }
                self.vibrate()
            } else if self.countdownNumber < 0 {
                // 倒数完成，开始真正的跑步
                timer.invalidate()
                self.countdownTimer = nil
                self.startActualRun()
            }
        }
        // 将倒计时Timer也添加到common RunLoop模式
        if let countdownTimer = countdownTimer {
            RunLoop.current.add(countdownTimer, forMode: .common)
        }
    }
    
    private func startActualRun() {
        state = .running
        startTime = Date()
        pausedTime = 0
        pauseStartTime = nil
        locationCoordinates = []
        lastLocation = nil
        lastAnnouncedTime = 0
        lastAnnouncedDistance = 0
        
        // 开始位置更新
        locationManager.startUpdatingLocation()
        
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.updateMetrics()
        }
        // 将Timer添加到common RunLoop模式，确保在滚动等情况下也能正常工作
        RunLoop.current.add(timer!, forMode: .common)
    }
    
    private func requestLocationPermission() {
        // 检查位置服务是否开启
        if !CLLocationManager.locationServicesEnabled() {
            locationServicesDisabled = true
            return
        }
        
        let status = locationManager.authorizationStatus
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if status == .denied || status == .restricted {
            locationPermissionDenied = true
        }
    }
    
    func pauseRun() {
        // 防止重复调用
        guard state == .running else { return }
        
        state = .paused
        timer?.invalidate()
        timer = nil
        // 停止位置更新
        locationManager.stopUpdatingLocation()
        // 记录暂停开始的时间
        pauseStartTime = Date()
        // 确保updateMetrics不再被调用，数据保持当前值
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
        // 恢复后，使用新的设置，重置播报基准点
        // 这样恢复后会基于当前时间和距离重新计算播报间隔
        lastAnnouncedTime = elapsedTime
        lastAnnouncedDistance = distance
        
        // 恢复位置更新
        locationManager.startUpdatingLocation()
        
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.updateMetrics()
        }
        // 将Timer添加到common RunLoop模式，确保在滚动等情况下也能正常工作
        RunLoop.current.add(timer!, forMode: .common)
    }
    
    func endRun() {
        state = .finished
        timer?.invalidate()
        timer = nil
        // 停止位置更新
        locationManager.stopUpdatingLocation()
    }
    
    func reset() {
        state = .notStarted
        elapsedTime = 0
        distance = 0
        pace = 0
        countdownNumber = 3
        startTime = nil
        pausedTime = 0
        pauseStartTime = nil
        locationCoordinates = []
        lastLocation = nil
        lastAnnouncedTime = 0
        lastAnnouncedDistance = 0
        locationPermissionDenied = false
        locationServicesDisabled = false
        timer?.invalidate()
        timer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        locationManager.stopUpdatingLocation()
        // 如果语音合成器已初始化，停止播报
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
    }
    
    private func updateMetrics() {
        guard let startTime = startTime else { return }
        
        let currentTime = Date()
        elapsedTime = currentTime.timeIntervalSince(startTime) - pausedTime
        
        // 如果使用GPS，距离由GPS计算；否则使用模拟数据
        if locationCoordinates.isEmpty {
            // 计算距离（模拟）
            distance = 3.3 * elapsedTime / 1000.0 // 转换为公里
        }
        // 如果使用GPS，distance会在locationManager中更新
        
        // 计算配速（分钟/公里）
        // 配速 = 总时间（分钟）/ 总距离（公里）
        // 设置最小距离阈值（10米），避免距离太小时配速异常
        let minDistanceForPace: Double = 0.01 // 0.01公里 = 10米
        if distance >= minDistanceForPace && elapsedTime > 0 {
            pace = (elapsedTime / 60.0) / distance
        } else {
            pace = 0
        }
        
        // 检查是否需要语音播报
        checkAndAnnounce()
    }
    
    // MARK: - 语音播报
    
    private func checkAndAnnounce() {
        guard let settings = settingsStore?.settings else { return }
        
        // 检查时间播报（每X分钟）
        let timeIntervalSeconds = Double(settings.timeInterval) * 60.0
        if elapsedTime - lastAnnouncedTime >= timeIntervalSeconds {
            announceTime()
            lastAnnouncedTime = elapsedTime
        }
        
        // 检查距离播报（每Y公里）
        if distance - lastAnnouncedDistance >= settings.distanceInterval {
            announceDistance()
            lastAnnouncedDistance = distance
        }
    }
    
    private func announceTime() {
        // 检查是否开启语音播报
        guard let settings = settingsStore?.settings, settings.enableVoiceAnnouncement else {
            // 即使不播报，也震动一次
            vibrate()
            return
        }
        
        let hours = Int(elapsedTime) / 3600
        let minutes = (Int(elapsedTime) % 3600) / 60
        
        var announcement = ""
        if hours > 0 {
            announcement = "已经跑了\(hours)小时\(minutes)分钟"
        } else {
            announcement = "已经跑了\(minutes)分钟"
        }
        
        speak(announcement)
        vibrate() // 震动一次
    }
    
    private func announceDistance() {
        // 检查是否开启语音播报
        guard let settings = settingsStore?.settings, settings.enableVoiceAnnouncement else {
            // 即使不播报，也震动一次
            vibrate()
            return
        }
        
        let hours = Int(elapsedTime) / 3600
        let minutes = (Int(elapsedTime) % 3600) / 60
        let seconds = Int(elapsedTime) % 60
        
        var timeString = ""
        if hours > 0 {
            timeString = "\(hours)小时\(minutes)分钟"
        } else if minutes > 0 {
            timeString = "\(minutes)分钟\(seconds)秒"
        } else {
            timeString = "\(seconds)秒"
        }
        
        let distanceString: String
        if distance < 1.0 {
            let meters = Int(distance * 1000)
            distanceString = "\(meters)米"
        } else {
            distanceString = String(format: "%.2f公里", distance)
        }
        
        let announcement = "已经跑了\(distanceString)，耗时\(timeString)"
        speak(announcement)
        vibrate() // 震动一次
    }
    
    private func speak(_ text: String) {
        // 延迟初始化语音合成器（避免启动时阻塞）
        _ = speechSynthesizer // 触发懒加载
        
        // 确保音频会话已激活（在主线程异步执行，避免阻塞）
        DispatchQueue.main.async {
            do {
                try AVAudioSession.sharedInstance().setActive(true)
            } catch {
                print("激活音频会话失败: \(error.localizedDescription)")
            }
        }
        
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = 0.5 // 语速（0.0-1.0）
        utterance.volume = 1.0 // 音量（0.0-1.0）
        utterance.pitchMultiplier = 1.0 // 音调
        
        // 确保在播放前停止之前的播报（避免重叠）
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
        
        // 保存当前utterance，以便中断后恢复
        interruptedUtterance = utterance
        speechSynthesizer.speak(utterance)
    }
    
    // MARK: - 震动反馈
    
    private func vibrate() {
        impactFeedback.impactOccurred()
        // 准备下一次震动（提高响应速度）
        impactFeedback.prepare()
    }
    
    // MARK: - CLLocationManagerDelegate
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        
        // 过滤掉不准确的位置（精度要求更严格）
        guard location.horizontalAccuracy > 0 && location.horizontalAccuracy < 20 else { return }
        
        // 检查位置时间戳，过滤掉过时的位置数据
        let locationAge = -location.timestamp.timeIntervalSinceNow
        guard locationAge < 5.0 else { return } // 位置数据不能超过5秒
        
        // 如果有上一个位置，进行更严格的验证
        if let previousLocation = lastLocation {
            let distanceIncrement = location.distance(from: previousLocation) // 米
            let timeInterval = location.timestamp.timeIntervalSince(previousLocation.timestamp)
            
            // 计算速度（米/秒）
            let speed = timeInterval > 0 ? distanceIncrement / timeInterval : 0
            
            // 过滤条件：
            // 1. 距离增量不能太大（单次移动不超过200米，防止GPS漂移）
            // 2. 速度不能太快（跑步速度通常在0-10米/秒，约36公里/小时）
            // 3. 时间间隔不能太大（超过30秒的数据可能是GPS恢复后的跳跃）
            if distanceIncrement > 0 
                && distanceIncrement < 200 
                && speed < 10.0 
                && timeInterval < 30.0 
                && timeInterval > 0 {
                // 累加有效距离
                distance += distanceIncrement / 1000.0 // 转换为公里
                
                // 记录GPS坐标点
                let coordinate = LocationCoordinate(from: location)
                locationCoordinates.append(coordinate)
                
                self.lastLocation = location
            } else {
                // 数据异常，忽略此次更新，但保留上一个有效位置
                print("GPS数据异常被过滤: 距离=\(distanceIncrement)米, 速度=\(speed)米/秒, 时间间隔=\(timeInterval)秒")
            }
        } else {
            // 第一个GPS点，记录但不计算距离
            let coordinate = LocationCoordinate(from: location)
            locationCoordinates.append(coordinate)
            self.lastLocation = location
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("位置更新失败: \(error.localizedDescription)")
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        
        // 检查位置服务是否开启
        if !CLLocationManager.locationServicesEnabled() {
            locationServicesDisabled = true
            locationPermissionDenied = false
            return
        }
        
        // 检查权限状态
        if status == .denied || status == .restricted {
            locationPermissionDenied = true
            locationServicesDisabled = false
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            locationPermissionDenied = false
            locationServicesDisabled = false
        }
    }
    
    // 格式化时间显示
    func formattedTime(_ time: TimeInterval) -> String {
        let hours = Int(time) / 3600
        let minutes = Int(time) / 60 % 60
        let seconds = Int(time) % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    // 格式化距离显示
    func formattedDistance(_ distance: Double) -> String {
        if distance < 1.0 {
            return String(format: "%.2f", distance * 1000) + " 米"
        } else {
            return String(format: "%.2f", distance) + " 公里"
        }
    }
    
    // 格式化配速显示
    func formattedPace(_ pace: Double) -> String {
        if pace == 0 {
            return "--:--"
        }
        let minutes = Int(pace)
        let seconds = Int((pace - Double(minutes)) * 60)
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    // MARK: - AVSpeechSynthesizerDelegate
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        // 播报被取消（可能是中断）
        interruptedUtterance = utterance
    }
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        // 播报完成，清除中断标记
        if interruptedUtterance == utterance {
            interruptedUtterance = nil
        }
    }
}

