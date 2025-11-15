//
//  CadenceTracker.swift
//  DayDayRun
//
//  步频追踪管理 - 使用CoreMotion检测步频
//

import Foundation
import CoreMotion

protocol CadenceTrackerDelegate: AnyObject {
    func cadenceTrackerDidUpdate(_ cadence: Int) // 步频（步/分钟）
    func cadenceTrackerShouldTrack() -> Bool // 是否应该追踪步频（需要结合GPS判断是否在移动）
}

class CadenceTracker: NSObject {
    weak var delegate: CadenceTrackerDelegate?
    
    private let motionManager = CMMotionManager()
    private var accelerometerData: [(timestamp: Date, acceleration: Double)] = []
    private var lastStepTime: Date?
    private var stepCount: Int = 0
    private var cadenceUpdateTimer: Timer?
    
    private let stepDetectionThreshold: Double = 0.5 // 加速度阈值，用于检测步伐（提高阈值，减少误判）
    private let minStepInterval: TimeInterval = 0.3 // 最小步间隔（秒），防止重复计数
    private let cadenceWindow: TimeInterval = 10.0 // 计算步频的时间窗口（秒）
    private let minAccelerationForStep: Double = 0.6 // 最小加速度峰值，用于确认步伐（需要超过这个值才认为是有效步伐）
    private let stationaryThreshold: Double = 0.2 // 静止状态阈值，加速度变化小于此值认为静止
    
    var currentCadence: Int = 0 // 当前步频（步/分钟）
    private var recentAccelerations: [Double] = [] // 最近的加速度值，用于峰值检测
    private var isMoving: Bool = false // 是否在移动（需要结合GPS数据）
    
    override init() {
        super.init()
    }
    
    func startTracking() {
        // 检查设备是否支持加速度计
        guard motionManager.isAccelerometerAvailable else {
            print("设备不支持加速度计")
            return
        }
        
        // 重置数据
        reset()
        
        // 设置更新频率（每秒10次）
        motionManager.accelerometerUpdateInterval = 0.1
        
        // 开始加速度计更新
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] (data, error) in
            guard let self = self, let data = data else { return }
            
            // 计算总加速度（忽略重力）
            let acceleration = sqrt(
                pow(data.acceleration.x, 2) +
                pow(data.acceleration.y, 2) +
                pow(data.acceleration.z, 2)
            )
            
            self.processAccelerometerData(acceleration, timestamp: Date())
        }
        
        // 定期更新步频
        cadenceUpdateTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateCadence()
        }
        RunLoop.current.add(cadenceUpdateTimer!, forMode: .common)
    }
    
    func stopTracking() {
        motionManager.stopAccelerometerUpdates()
        cadenceUpdateTimer?.invalidate()
        cadenceUpdateTimer = nil
    }
    
    func reset() {
        stepCount = 0
        currentCadence = 0
        lastStepTime = nil
        accelerometerData.removeAll()
        recentAccelerations.removeAll()
        isMoving = false
        stopTracking()
    }
    
    private func processAccelerometerData(_ acceleration: Double, timestamp: Date) {
        // 检查是否应该追踪（需要结合GPS判断是否在移动）
        guard delegate?.cadenceTrackerShouldTrack() ?? false else {
            // 如果没有移动，重置步频
            if currentCadence > 0 {
                currentCadence = 0
                delegate?.cadenceTrackerDidUpdate(0)
            }
            return
        }
        
        // 保存加速度数据（只保留最近的数据）
        accelerometerData.append((timestamp: timestamp, acceleration: acceleration))
        
        // 保存最近的加速度值用于峰值检测（保留最近0.5秒的数据）
        recentAccelerations.append(acceleration)
        let cutoffTime = timestamp.addingTimeInterval(-0.5)
        let cutoffIndex = accelerometerData.firstIndex { $0.timestamp >= cutoffTime } ?? 0
        if recentAccelerations.count > 10 { // 保留最近10个值（约1秒的数据）
            recentAccelerations.removeFirst()
        }
        
        // 只保留最近2秒的数据
        accelerometerData.removeAll { $0.timestamp < cutoffTime }
        
        // 检测静止状态：如果加速度变化很小，认为静止
        if recentAccelerations.count >= 5 {
            let avgAcceleration = recentAccelerations.reduce(0, +) / Double(recentAccelerations.count)
            let variance = recentAccelerations.map { pow($0 - avgAcceleration, 2) }.reduce(0, +) / Double(recentAccelerations.count)
            let stdDev = sqrt(variance)
            
            // 如果标准差很小，说明设备静止
            if stdDev < stationaryThreshold {
                return // 静止状态，不检测步伐
            }
        }
        
        // 使用峰值检测：只有当加速度超过阈值，且是局部峰值时才认为是步伐
        if acceleration > stepDetectionThreshold {
            // 检查是否是局部峰值（比前后几个值都大）
            let isPeak = recentAccelerations.count >= 3 ? 
                acceleration >= recentAccelerations.suffix(3).max() ?? 0 : true
            
            if isPeak && acceleration > minAccelerationForStep {
                // 检查是否距离上次步伐足够远（防止重复计数）
                if let lastStepTime = lastStepTime {
                    let timeSinceLastStep = timestamp.timeIntervalSince(lastStepTime)
                    if timeSinceLastStep >= minStepInterval {
                        // 检测到新步伐
                        stepCount += 1
                        self.lastStepTime = timestamp
                    }
                } else {
                    // 第一个步伐
                    stepCount += 1
                    lastStepTime = timestamp
                }
            }
        }
    }
    
    private func updateCadence() {
        // 检查是否应该追踪（需要结合GPS判断是否在移动）
        guard delegate?.cadenceTrackerShouldTrack() ?? false else {
            // 如果没有移动，重置步频
            if currentCadence > 0 {
                currentCadence = 0
                delegate?.cadenceTrackerDidUpdate(0)
            }
            return
        }
        
        let now = Date()
        let windowStart = now.addingTimeInterval(-cadenceWindow)
        
        // 计算时间窗口内的有效步数（使用步数计数，而不是简单的加速度阈值）
        // 我们需要统计实际检测到的步伐，而不是所有超过阈值的数据点
        var validSteps = 0
        var lastStepTimeInWindow: Date?
        
        for data in accelerometerData where data.timestamp >= windowStart {
            if data.acceleration > stepDetectionThreshold && data.acceleration > minAccelerationForStep {
                if let lastTime = lastStepTimeInWindow {
                    let timeSinceLastStep = data.timestamp.timeIntervalSince(lastTime)
                    if timeSinceLastStep >= minStepInterval {
                        validSteps += 1
                        lastStepTimeInWindow = data.timestamp
                    }
                } else {
                    validSteps += 1
                    lastStepTimeInWindow = data.timestamp
                }
            }
        }
        
        // 计算步频（步/分钟）
        // 由于我们使用10秒窗口，步频 = (步数 / 10秒) * 60
        let newCadence = Int((Double(validSteps) / cadenceWindow) * 60.0)
        
        // 平滑处理：使用加权平均，避免步频跳动太大
        if currentCadence == 0 {
            currentCadence = newCadence
        } else {
            // 70%旧值 + 30%新值，实现平滑
            currentCadence = Int(Double(currentCadence) * 0.7 + Double(newCadence) * 0.3)
        }
        
        // 通知代理
        delegate?.cadenceTrackerDidUpdate(currentCadence)
    }
}

