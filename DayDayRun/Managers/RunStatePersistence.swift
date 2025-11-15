//
//  RunStatePersistence.swift
//  DayDayRun
//
//  跑步状态持久化管理 - 防止数据丢失
//

import Foundation

/// 未完成的跑步状态（用于恢复）
struct IncompleteRunState: Codable {
    let id: UUID
    let startTime: Date
    let pausedTime: TimeInterval // 累积的暂停时间
    let pauseStartTime: Date? // 当前暂停开始的时间
    let distance: Double // 距离（公里）
    let locationCoordinates: [LocationCoordinate] // GPS轨迹点
    let cadenceSum: Int // 步频累积值
    let cadenceCount: Int // 步频更新次数
    let state: String // 跑步状态（running/paused）
    let lastSaveTime: Date // 最后保存时间
    
    init(id: UUID = UUID(), startTime: Date, pausedTime: TimeInterval, pauseStartTime: Date?, distance: Double, locationCoordinates: [LocationCoordinate], cadenceSum: Int, cadenceCount: Int, state: String, lastSaveTime: Date = Date()) {
        self.id = id
        self.startTime = startTime
        self.pausedTime = pausedTime
        self.pauseStartTime = pauseStartTime
        self.distance = distance
        self.locationCoordinates = locationCoordinates
        self.cadenceSum = cadenceSum
        self.cadenceCount = cadenceCount
        self.state = state
        self.lastSaveTime = lastSaveTime
    }
}

class RunStatePersistence {
    private let saveKey = "IncompleteRunState"
    private let saveInterval: TimeInterval = 30.0 // 每30秒自动保存一次
    
    /// 保存跑步状态
    func saveRunState(startTime: Date?, pausedTime: TimeInterval, pauseStartTime: Date?, distance: Double, locationCoordinates: [LocationCoordinate], cadenceSum: Int, cadenceCount: Int, state: RunState) {
        // 只在跑步或暂停状态下保存
        guard state == .running || state == .paused else {
            return
        }
        
        let stateString = state == .running ? "running" : "paused"
        let incompleteState = IncompleteRunState(
            startTime: startTime ?? Date(),
            pausedTime: pausedTime,
            pauseStartTime: pauseStartTime,
            distance: distance,
            locationCoordinates: locationCoordinates,
            cadenceSum: cadenceSum,
            cadenceCount: cadenceCount,
            state: stateString
        )
        
        // 使用JSONEncoder编码
        if let encoded = try? JSONEncoder().encode(incompleteState) {
            // 保存到UserDefaults
            UserDefaults.standard.set(encoded, forKey: saveKey)
            UserDefaults.standard.synchronize()
            let elapsedTime = abs(incompleteState.startTime.timeIntervalSinceNow) - incompleteState.pausedTime
            print("跑步状态已自动保存: 距离=\(String(format: "%.2f", incompleteState.distance))公里, 时间=\(Int(elapsedTime))秒")
        }
    }
    
    /// 加载未完成的跑步状态
    func loadIncompleteRunState() -> IncompleteRunState? {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let state = try? JSONDecoder().decode(IncompleteRunState.self, from: data) else {
            return nil
        }
        
        // 检查保存时间，如果超过24小时，认为已过期
        let hoursSinceSave = abs(state.lastSaveTime.timeIntervalSinceNow) / 3600.0
        if hoursSinceSave > 24 {
            // 超过24小时，清除过期数据
            clearIncompleteRunState()
            return nil
        }
        
        return state
    }
    
    /// 清除未完成的跑步状态
    func clearIncompleteRunState() {
        UserDefaults.standard.removeObject(forKey: saveKey)
        UserDefaults.standard.synchronize()
    }
    
    /// 检查是否存在未完成的跑步
    func hasIncompleteRun() -> Bool {
        return loadIncompleteRunState() != nil
    }
    
    /// 获取保存间隔
    var autoSaveInterval: TimeInterval {
        return saveInterval
    }
}

