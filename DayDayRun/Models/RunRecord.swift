//
//  RunRecord.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import Foundation

struct RunRecord: Identifiable, Codable {
    let id: UUID
    let date: Date
    let duration: TimeInterval // 总耗时（秒）
    let distance: Double // 距离（公里）
    let averagePace: Double // 平均配速（分钟/公里）
    let averageCadence: Int // 平均步频（步/分钟）
    let coordinates: [LocationCoordinate] // GPS轨迹点
    
    init(id: UUID = UUID(), date: Date = Date(), duration: TimeInterval, distance: Double, averagePace: Double, averageCadence: Int = 0, coordinates: [LocationCoordinate] = []) {
        self.id = id
        self.date = date
        self.duration = duration
        self.distance = distance
        self.averagePace = averagePace
        self.averageCadence = averageCadence
        self.coordinates = coordinates
    }
    
    // 从RunManager创建记录
    init(from runManager: RunManager) {
        self.id = UUID()
        self.date = Date()
        self.duration = runManager.elapsedTime
        self.distance = runManager.distance
        self.averagePace = runManager.pace > 0 ? runManager.pace : 0
        self.averageCadence = runManager.averageCadence
        self.coordinates = runManager.locationCoordinates
    }
}

