//
//  LocationTracker.swift
//  DayDayRun
//
//  GPS定位跟踪管理
//

import Foundation
import CoreLocation

protocol LocationTrackerDelegate: AnyObject {
    func locationTrackerDidUpdateDistance(_ distance: Double)
    func locationTrackerDidUpdateCoordinate(_ coordinate: LocationCoordinate)
    func locationTrackerDidChangePermission(denied: Bool, servicesDisabled: Bool)
    func locationTrackerDidDetectWeakSignal() // GPS信号弱提示
}

class LocationTracker: NSObject, CLLocationManagerDelegate {
    weak var delegate: LocationTrackerDelegate?
    
    private let locationManager = CLLocationManager()
    private var lastLocation: CLLocation?
    private var samplingTimer: Timer? // 固定时间间隔采样定时器
    private var lastSamplingTime: Date? // 上次采样时间
    private var lastWeakSignalAlertTime: Date? // 上次弱信号提示时间
    private var weakSignalCount: Int = 0 // 连续弱信号计数
    
    // 模拟模式
    private var simulationMode: SimulationMode?
    private var isSimulationMode: Bool = false
    
    var locationPermissionDenied: Bool = false
    var locationServicesDisabled: Bool = false
    var gpsSamplingInterval: Int = 5 // GPS采样时间间隔（秒），默认5秒
    
    private let weakSignalThreshold: Double = 15.0 // 弱信号阈值（米），horizontalAccuracy > 15米认为信号弱
    private let weakSignalAlertInterval: TimeInterval = 30.0 // 弱信号提示间隔（秒），避免频繁播报
    
    override init() {
        super.init()
        setupLocationManager()
    }
    
    private func setupLocationManager() {
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = 5 // 每5米更新一次位置（距离采样）
        locationManager.allowsBackgroundLocationUpdates = false
        locationManager.pausesLocationUpdatesAutomatically = false
    }
    
    func startTracking() {
        // 如果启用模拟模式，使用模拟数据
        if isSimulationMode, let simulation = simulationMode {
            simulation.start()
            return
        }
        
        // 设置delegate（延迟到需要时，避免启动时初始化位置服务）
        if locationManager.delegate == nil {
            locationManager.delegate = self
        }
        
        // 请求位置权限
        requestLocationPermission()
        
        // 开始位置更新（距离采样）
        locationManager.startUpdatingLocation()
        
        // 启动固定时间间隔采样定时器
        startTimeBasedSampling()
    }
    
    /// 启用模拟模式
    func enableSimulationMode(scenario: TestScenario) {
        isSimulationMode = true
        if simulationMode == nil {
            simulationMode = SimulationMode()
            // 将 LocationTracker 的 delegate 传递给 SimulationMode
            // 这样 SimulationMode 可以直接通知 RunManager
            simulationMode?.delegate = delegate
        }
        simulationMode?.setScenario(scenario)
        simulationMode?.setUpdateInterval(TimeInterval(gpsSamplingInterval))
    }
    
    /// 禁用模拟模式
    func disableSimulationMode() {
        isSimulationMode = false
        simulationMode?.stop()
    }
    
    private func startTimeBasedSampling() {
        lastSamplingTime = Date()
        
        // 创建定时器，按固定间隔采样
        samplingTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(gpsSamplingInterval), repeats: true) { [weak self] _ in
            self?.performTimeBasedSampling()
        }
        // 将Timer添加到common RunLoop模式，确保在滚动等情况下也能正常工作
        if let timer = samplingTimer {
            RunLoop.current.add(timer, forMode: .common)
        }
    }
    
    private func performTimeBasedSampling() {
        // 获取当前位置（如果可用）
        if let location = locationManager.location {
            // 验证位置有效性
            guard location.horizontalAccuracy > 0 && location.horizontalAccuracy < 20 else { return }
            let locationAge = -location.timestamp.timeIntervalSinceNow
            guard locationAge < 5.0 else { return }
            
            // 记录坐标点（即使距离没有变化）
            let coordinate = LocationCoordinate(from: location)
            delegate?.locationTrackerDidUpdateCoordinate(coordinate)
            
            // 如果有上一个位置，检查距离变化
            if let previousLocation = lastLocation {
                let distanceIncrement = location.distance(from: previousLocation) // 米
                
                // 如果距离有变化，更新距离
                if distanceIncrement > 0 && distanceIncrement < 200 {
                    let distanceInKm = distanceIncrement / 1000.0 // 转换为公里
                    delegate?.locationTrackerDidUpdateDistance(distanceInKm)
                    self.lastLocation = location
                }
            } else {
                // 第一个GPS点
                self.lastLocation = location
            }
        }
    }
    
    func stopTracking() {
        if isSimulationMode {
            simulationMode?.stop()
        } else {
            locationManager.stopUpdatingLocation()
            samplingTimer?.invalidate()
            samplingTimer = nil
            lastSamplingTime = nil
        }
    }
    
    func reset() {
        lastLocation = nil
        locationPermissionDenied = false
        locationServicesDisabled = false
        
        if isSimulationMode {
            simulationMode?.reset()
        } else {
            locationManager.stopUpdatingLocation()
            samplingTimer?.invalidate()
            samplingTimer = nil
            lastSamplingTime = nil
        }
        
        lastWeakSignalAlertTime = nil
        weakSignalCount = 0
    }
    
    /// 设置GPS采样间隔（同时更新模拟模式）
    func setSamplingInterval(_ interval: Int) {
        gpsSamplingInterval = interval
        if isSimulationMode {
            simulationMode?.setUpdateInterval(TimeInterval(interval))
        } else {
            if samplingTimer != nil {
                samplingTimer?.invalidate()
                samplingTimer = nil
                startTimeBasedSampling()
            }
        }
    }
    
    // MARK: - GPS信号强度检测
    
    private func checkGPSSignalStrength(_ location: CLLocation) {
        // 检查horizontalAccuracy（水平精度）
        // 值越小表示精度越高，值越大表示精度越低（信号弱）
        // 通常：< 10米 = 良好，10-20米 = 一般，> 20米 = 弱
        
        if location.horizontalAccuracy > weakSignalThreshold {
            // 信号弱
            weakSignalCount += 1
            
            // 连续3次检测到弱信号，且距离上次提示超过30秒，才进行提示
            if weakSignalCount >= 3 {
                let now = Date()
                if let lastAlertTime = lastWeakSignalAlertTime {
                    let timeSinceLastAlert = now.timeIntervalSince(lastAlertTime)
                    if timeSinceLastAlert >= weakSignalAlertInterval {
                        delegate?.locationTrackerDidDetectWeakSignal()
                        lastWeakSignalAlertTime = now
                        weakSignalCount = 0 // 重置计数
                    }
                } else {
                    // 第一次检测到弱信号
                    delegate?.locationTrackerDidDetectWeakSignal()
                    lastWeakSignalAlertTime = now
                    weakSignalCount = 0 // 重置计数
                }
            }
        } else {
            // 信号正常，重置计数
            weakSignalCount = 0
        }
    }
    
    private func requestLocationPermission() {
        // 检查位置服务是否开启
        if !CLLocationManager.locationServicesEnabled() {
            locationServicesDisabled = true
            delegate?.locationTrackerDidChangePermission(denied: false, servicesDisabled: true)
            return
        }
        
        let status = locationManager.authorizationStatus
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if status == .denied || status == .restricted {
            locationPermissionDenied = true
            delegate?.locationTrackerDidChangePermission(denied: true, servicesDisabled: false)
        }
    }
    
    // MARK: - CLLocationManagerDelegate
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        
        // 检测GPS信号强度
        checkGPSSignalStrength(location)
        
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
                let distanceInKm = distanceIncrement / 1000.0 // 转换为公里
                delegate?.locationTrackerDidUpdateDistance(distanceInKm)
                
                // 记录GPS坐标点
                let coordinate = LocationCoordinate(from: location)
                delegate?.locationTrackerDidUpdateCoordinate(coordinate)
                
                self.lastLocation = location
            } else {
                // 数据异常，忽略此次更新，但保留上一个有效位置
                print("GPS数据异常被过滤: 距离=\(distanceIncrement)米, 速度=\(speed)米/秒, 时间间隔=\(timeInterval)秒")
            }
        } else {
            // 第一个GPS点，记录但不计算距离
            let coordinate = LocationCoordinate(from: location)
            delegate?.locationTrackerDidUpdateCoordinate(coordinate)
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
            delegate?.locationTrackerDidChangePermission(denied: false, servicesDisabled: true)
            return
        }
        
        // 检查权限状态
        if status == .denied || status == .restricted {
            locationPermissionDenied = true
            locationServicesDisabled = false
            delegate?.locationTrackerDidChangePermission(denied: true, servicesDisabled: false)
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            locationPermissionDenied = false
            locationServicesDisabled = false
            delegate?.locationTrackerDidChangePermission(denied: false, servicesDisabled: false)
        }
    }
}

