//
//  RunRecordStore.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import Foundation

class RunRecordStore: ObservableObject {
    @Published var records: [RunRecord] = []
    
    private let saveKey = "RunRecords"
    
    init() {
        // 异步加载记录，避免启动时阻塞
        DispatchQueue.main.async { [weak self] in
            self?.loadRecords()
        }
    }
    
    /// 保存记录的结果
    enum SaveResult {
        case success
        case failed(reason: String, record: RunRecord)
    }
    
    /// 添加记录
    /// - Parameter record: 要保存的记录
    /// - Parameter forceSave: 是否强制保存（即使不满足条件）
    /// - Returns: 保存结果
    @discardableResult
    func addRecord(_ record: RunRecord, forceSave: Bool = false) -> SaveResult {
        // 数据验证：距离小于10米或时间小于5秒的记录不保存
        let minDistance: Double = 0.01 // 10米 = 0.01公里
        let minDuration: TimeInterval = 5.0 // 5秒
        
        // 检查是否满足条件
        var reasons: [String] = []
        if record.distance < minDistance {
            reasons.append("距离过短（\(RunMetricsFormatter.formattedDistanceForStatistics(record.distance))，需要至少0.01公里）")
        }
        if record.duration < minDuration {
            reasons.append("时间过短（\(Int(record.duration))秒，需要至少5秒）")
        }
        
        // 如果不满足条件且不强制保存，返回失败
        if !reasons.isEmpty && !forceSave {
            let reason = reasons.joined(separator: "；")
            print("记录未保存：\(reason)")
            return .failed(reason: reason, record: record)
        }
        
        // 保存记录
        records.insert(record, at: 0) // 最新的记录放在最前面
        // 确保按日期倒序排列
        records.sort { $0.date > $1.date }
        saveRecords()
        return .success
    }
    
    func deleteRecord(_ record: RunRecord) {
        records.removeAll { $0.id == record.id }
        saveRecords()
    }
    
    private func saveRecords() {
        if let encoded = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }
    
    private func loadRecords() {
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode([RunRecord].self, from: data) {
            // 按日期倒序排列（最新的在前）
            records = decoded.sorted { $0.date > $1.date }
        }
    }
    
    // MARK: - 统计功能
    
    /// 最近一次跑步记录
    var lastRecord: RunRecord? {
        records.first
    }
    
    /// 总跑步次数
    var totalRuns: Int {
        records.count
    }
    
    /// 总距离（公里）
    var totalDistance: Double {
        records.reduce(0) { $0 + $1.distance }
    }
    
    /// 总时间（秒）
    var totalDuration: TimeInterval {
        records.reduce(0) { $0 + $1.duration }
    }
    
    /// 平均配速（分钟/公里）
    var averagePace: Double {
        let totalDistance = self.totalDistance
        let totalTime = totalDuration / 60.0 // 转换为分钟
        guard totalDistance > 0 && totalTime > 0 else {
            return 0
        }
        return totalTime / totalDistance
    }
    
    /// 平均步频（步/分钟）
    var averageCadence: Int {
        let recordsWithCadence = records.filter { $0.averageCadence > 0 }
        guard !recordsWithCadence.isEmpty else {
            return 0
        }
        let totalCadence = recordsWithCadence.reduce(0) { $0 + $1.averageCadence }
        return totalCadence / recordsWithCadence.count
    }
    
    /// 格式化总距离（统一使用公里，保留2位小数）
    func formattedTotalDistance() -> String {
        return RunMetricsFormatter.formattedDistanceForStatistics(totalDistance)
    }
    
    /// 格式化总时间
    func formattedTotalDuration() -> String {
        let hours = Int(totalDuration) / 3600
        let minutes = Int(totalDuration) / 60 % 60
        let seconds = Int(totalDuration) % 60
        
        if hours > 0 {
            return String(format: "%d小时%d分%d秒", hours, minutes, seconds)
        } else if minutes > 0 {
            return String(format: "%d分%d秒", minutes, seconds)
        } else {
            return String(format: "%d秒", seconds)
        }
    }
    
    /// 格式化平均配速（格式：5'30" /km）
    func formattedAveragePace() -> String {
        if averagePace == 0 {
            return "--'--\" /km"
        }
        let minutes = Int(averagePace)
        let seconds = Int((averagePace - Double(minutes)) * 60)
        return String(format: "%d'%02d\" /km", minutes, seconds)
    }
    
    // MARK: - 本周统计
    
    /// 获取本周的开始日期（周一）
    private var weekStartDate: Date {
        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)
        return calendar.date(from: components) ?? now
    }
    
    /// 本周的跑步记录
    var thisWeekRecords: [RunRecord] {
        let weekStart = weekStartDate
        let weekEnd = Calendar.current.date(byAdding: .day, value: 7, to: weekStart) ?? Date()
        return records.filter { record in
            record.date >= weekStart && record.date < weekEnd
        }
    }
    
    /// 本周跑步次数
    var thisWeekRuns: Int {
        thisWeekRecords.count
    }
    
    /// 本周总距离（公里）
    var thisWeekDistance: Double {
        thisWeekRecords.reduce(0) { $0 + $1.distance }
    }
    
    /// 本周总时间（秒）
    var thisWeekDuration: TimeInterval {
        thisWeekRecords.reduce(0) { $0 + $1.duration }
    }
    
    /// 本周平均配速（分钟/公里）
    var thisWeekAveragePace: Double {
        let distance = thisWeekDistance
        let time = thisWeekDuration / 60.0 // 转换为分钟
        guard distance > 0 && time > 0 else {
            return 0
        }
        return time / distance
    }
    
    /// 本周平均步频（步/分钟）
    var thisWeekAverageCadence: Int {
        let recordsWithCadence = thisWeekRecords.filter { $0.averageCadence > 0 }
        guard !recordsWithCadence.isEmpty else {
            return 0
        }
        let totalCadence = recordsWithCadence.reduce(0) { $0 + $1.averageCadence }
        return totalCadence / recordsWithCadence.count
    }
    
    /// 格式化本周总距离（统一使用公里，保留2位小数）
    func formattedThisWeekDistance() -> String {
        return RunMetricsFormatter.formattedDistanceForStatistics(thisWeekDistance)
    }
    
    /// 格式化本周总时间
    func formattedThisWeekDuration() -> String {
        let hours = Int(thisWeekDuration) / 3600
        let minutes = Int(thisWeekDuration) / 60 % 60
        let seconds = Int(thisWeekDuration) % 60
        
        if hours > 0 {
            return String(format: "%d小时%d分", hours, minutes)
        } else if minutes > 0 {
            return String(format: "%d分%d秒", minutes, seconds)
        } else {
            return String(format: "%d秒", seconds)
        }
    }
    
    /// 格式化本周平均配速（格式：5'30" /km）
    func formattedThisWeekAveragePace() -> String {
        if thisWeekAveragePace == 0 {
            return "--'--\" /km"
        }
        let minutes = Int(thisWeekAveragePace)
        let seconds = Int((thisWeekAveragePace - Double(minutes)) * 60)
        return String(format: "%d'%02d\" /km", minutes, seconds)
    }
}

