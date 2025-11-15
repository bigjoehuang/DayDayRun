//
//  SimulationMode.swift
//  DayDayRun
//
//  模拟模式 - 用于开发和测试
//

import Foundation
import CoreLocation

/// 测试场景类型
enum TestScenario: String, CaseIterable, Codable {
    case normal = "正常跑步" // 正常跑步，速度约5分钟/公里
    case fast = "快速跑步" // 快速跑步，速度约4分钟/公里
    case slow = "慢速跑步" // 慢速跑步，速度约6分钟/公里
    case gpsDrift = "GPS漂移" // GPS漂移，位置不准确
    case signalLoss = "信号丢失" // GPS信号丢失，偶尔有数据
    case stationary = "静止不动" // 静止不动，测试步频检测
    case interval = "间歇跑步" // 间歇跑步，跑一段停一段
    
    var description: String {
        return self.rawValue
    }
}

/// 模拟GPS数据生成器
class SimulationMode {
    private var startLocation: CLLocation
    private var currentLocation: CLLocation
    private var lastUpdateTime: Date?
    private var scenario: TestScenario = .normal
    private var simulationTimer: Timer?
    private var updateInterval: TimeInterval = 5.0
    
    // 模拟参数
    private var baseSpeed: Double = 0 // 基础速度（米/秒）
    private var distanceTraveled: Double = 0 // 已移动距离（米）
    private var isPaused: Bool = false // 是否暂停（用于间歇跑步）
    private var pauseStartTime: Date? // 暂停开始时间
    
    weak var delegate: LocationTrackerDelegate?
    
    init() {
        // 设置初始位置（使用一个固定的起点，比如北京天安门）
        startLocation = CLLocation(latitude: 39.9042, longitude: 116.4074)
        currentLocation = startLocation
    }
    
    /// 设置测试场景
    func setScenario(_ scenario: TestScenario) {
        self.scenario = scenario
        updateScenarioParameters()
    }
    
    /// 更新场景参数
    private func updateScenarioParameters() {
        switch scenario {
        case .normal:
            baseSpeed = 3.33 // 5分钟/公里 = 3.33米/秒
        case .fast:
            baseSpeed = 4.17 // 4分钟/公里 = 4.17米/秒
        case .slow:
            baseSpeed = 2.78 // 6分钟/公里 = 2.78米/秒
        case .gpsDrift:
            baseSpeed = 3.33
        case .signalLoss:
            baseSpeed = 3.33
        case .stationary:
            baseSpeed = 0
        case .interval:
            baseSpeed = 3.33
        }
        isPaused = false
        pauseStartTime = nil
    }
    
    /// 设置更新间隔
    func setUpdateInterval(_ interval: TimeInterval) {
        updateInterval = interval
        if simulationTimer != nil {
            stop()
            start()
        }
    }
    
    /// 开始模拟
    func start() {
        currentLocation = startLocation
        lastUpdateTime = Date()
        distanceTraveled = 0
        updateScenarioParameters()
        
        // 创建定时器，按间隔更新位置
        simulationTimer = Timer.scheduledTimer(withTimeInterval: updateInterval, repeats: true) { [weak self] _ in
            self?.updateLocation()
        }
        if let timer = simulationTimer {
            RunLoop.current.add(timer, forMode: .common)
        }
        
        // 立即发送第一个位置
        sendLocationUpdate()
    }
    
    /// 停止模拟
    func stop() {
        simulationTimer?.invalidate()
        simulationTimer = nil
        lastUpdateTime = nil
    }
    
    /// 重置模拟
    func reset() {
        stop()
        currentLocation = startLocation
        distanceTraveled = 0
        isPaused = false
        pauseStartTime = nil
    }
    
    /// 更新位置
    private func updateLocation() {
        guard let lastUpdateTime = lastUpdateTime else { return }
        
        let now = Date()
        let timeInterval = now.timeIntervalSince(lastUpdateTime)
        
        // 处理间歇跑步场景
        if scenario == .interval {
            if isPaused {
                if let pauseStart = pauseStartTime, now.timeIntervalSince(pauseStart) >= 10.0 {
                    isPaused = false
                    self.pauseStartTime = nil
                }
            } else {
                if distanceTraveled.truncatingRemainder(dividingBy: 100) < 30 {
                    isPaused = true
                    pauseStartTime = now
                }
            }
        }
        
        // 如果暂停，不更新位置
        if isPaused {
            self.lastUpdateTime = now
            return
        }
        
        // 处理信号丢失场景
        if scenario == .signalLoss {
            if Double.random(in: 0...1) < 0.3 {
                self.lastUpdateTime = now
                return
            }
        }
        
        // 计算移动距离
        let distanceIncrement = baseSpeed * timeInterval
        distanceTraveled += distanceIncrement
        
        // 保存上一个位置
        let previousLocation = currentLocation
        
        // 计算新位置（向东北方向移动）
        let newLocation = calculateNewLocation(from: currentLocation, distance: distanceIncrement)
        
        // 处理GPS漂移
        if scenario == .gpsDrift {
            let driftLat = Double.random(in: -0.0001...0.0001)
            let driftLon = Double.random(in: -0.0001...0.0001)
            currentLocation = CLLocation(
                latitude: newLocation.coordinate.latitude + driftLat,
                longitude: newLocation.coordinate.longitude + driftLon
            )
        } else {
            currentLocation = newLocation
        }
        
        // 发送位置更新
        sendLocationUpdate()
        
        // 发送距离更新
        let distanceInKm = distanceIncrement / 1000.0
        if distanceInKm > 0 && distanceInKm < 0.2 {
            delegate?.locationTrackerDidUpdateDistance(distanceInKm)
        }
        
        self.lastUpdateTime = now
    }
    
    /// 计算新位置
    private func calculateNewLocation(from location: CLLocation, distance: Double) -> CLLocation {
        // 使用简单的方向（东北方向，45度角）
        let bearing = Double.pi / 4.0 // 45度（东北方向）
        
        let lat1 = location.coordinate.latitude * Double.pi / 180.0
        let lon1 = location.coordinate.longitude * Double.pi / 180.0
        
        let R = 6371000.0 // 地球半径（米）
        let d = distance / R // 距离（弧度）
        
        let lat2 = asin(sin(lat1) * cos(d) + cos(lat1) * sin(d) * cos(bearing))
        let lon2 = lon1 + atan2(sin(bearing) * sin(d) * cos(lat1), cos(d) - sin(lat1) * sin(lat2))
        
        return CLLocation(
            latitude: lat2 * 180.0 / Double.pi,
            longitude: lon2 * 180.0 / Double.pi
        )
    }
    
    /// 发送位置更新
    private func sendLocationUpdate() {
        // 根据场景设置不同的精度
        var horizontalAccuracy: Double = 5.0
        
        switch scenario {
        case .gpsDrift:
            horizontalAccuracy = Double.random(in: 15...25)
        case .signalLoss:
            horizontalAccuracy = Double.random(in: 10...20)
        default:
            horizontalAccuracy = Double.random(in: 3...8)
        }
        
        // 发送坐标更新
        let coordinate = LocationCoordinate(
            latitude: currentLocation.coordinate.latitude,
            longitude: currentLocation.coordinate.longitude
        )
        delegate?.locationTrackerDidUpdateCoordinate(coordinate)
        
        // 检查是否需要发送弱信号提示
        if horizontalAccuracy > 15.0 {
            delegate?.locationTrackerDidDetectWeakSignal()
        }
    }
}

