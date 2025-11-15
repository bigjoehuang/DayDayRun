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
}

class CadenceTracker: NSObject {
    weak var delegate: CadenceTrackerDelegate?
    
    private let motionManager = CMMotionManager()
    private var accelerometerData: [(timestamp: Date, acceleration: Double)] = []
    private var lastStepTime: Date?
    private var stepCount: Int = 0
    private var cadenceUpdateTimer: Timer?
    
    private let stepDetectionThreshold: Double = 0.3 // 加速度阈值，用于检测步伐
    private let minStepInterval: TimeInterval = 0.3 // 最小步间隔（秒），防止重复计数
    private let cadenceWindow: TimeInterval = 10.0 // 计算步频的时间窗口（秒）
    
    var currentCadence: Int = 0 // 当前步频（步/分钟）
    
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
        stopTracking()
    }
    
    private func processAccelerometerData(_ acceleration: Double, timestamp: Date) {
        // 保存加速度数据（只保留最近的数据）
        accelerometerData.append((timestamp: timestamp, acceleration: acceleration))
        
        // 只保留最近2秒的数据
        let cutoffTime = timestamp.addingTimeInterval(-2.0)
        accelerometerData.removeAll { $0.timestamp < cutoffTime }
        
        // 检测步伐：当加速度超过阈值时，可能是一个步伐
        if acceleration > stepDetectionThreshold {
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
    
    private func updateCadence() {
        let now = Date()
        let windowStart = now.addingTimeInterval(-cadenceWindow)
        
        // 计算时间窗口内的步数
        let stepsInWindow = accelerometerData.filter { data in
            data.timestamp >= windowStart && data.acceleration > stepDetectionThreshold
        }.count
        
        // 计算步频（步/分钟）
        // 由于我们使用10秒窗口，步频 = (步数 / 10秒) * 60
        let newCadence = Int((Double(stepsInWindow) / cadenceWindow) * 60.0)
        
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

