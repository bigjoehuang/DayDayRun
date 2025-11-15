//
//  RunMetricsFormatter.swift
//  DayDayRun
//
//  跑步指标格式化工具
//

import Foundation

struct RunMetricsFormatter {
    // 格式化时间显示
    static func formattedTime(_ time: TimeInterval) -> String {
        // 确保时间不为负数
        let safeTime = max(0, time)
        let hours = Int(safeTime) / 3600
        let minutes = Int(safeTime) / 60 % 60
        let seconds = Int(safeTime) % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    // 格式化距离显示（统一使用公里，保留2位小数）
    static func formattedDistance(_ distance: Double) -> String {
        // 确保距离不为负数
        let safeDistance = max(0, distance)
        return String(format: "%.2f", safeDistance) + " 公里"
    }
    
    // 格式化统计距离（统一使用公里，保留2位小数，用于统计显示）
    static func formattedDistanceForStatistics(_ distance: Double) -> String {
        // 确保距离不为负数
        let safeDistance = max(0, distance)
        return String(format: "%.2f 公里", safeDistance)
    }
    
    // 格式化配速显示（格式：5'30" /km）
    static func formattedPace(_ pace: Double) -> String {
        // 确保配速不为负数
        let safePace = max(0, pace)
        if safePace == 0 {
            return "--'--\" /km"
        }
        let minutes = Int(safePace)
        let seconds = Int((safePace - Double(minutes)) * 60)
        // 确保秒数不为负数
        let safeSeconds = max(0, seconds)
        return String(format: "%d'%02d\" /km", minutes, safeSeconds)
    }
}

