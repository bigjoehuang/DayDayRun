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
        let hours = Int(time) / 3600
        let minutes = Int(time) / 60 % 60
        let seconds = Int(time) % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    // 格式化距离显示（统一使用公里，保留1位小数）
    static func formattedDistance(_ distance: Double) -> String {
        return String(format: "%.1f", distance) + " 公里"
    }
    
    // 格式化配速显示（格式：5'30" /km）
    static func formattedPace(_ pace: Double) -> String {
        if pace == 0 {
            return "--'--\" /km"
        }
        let minutes = Int(pace)
        let seconds = Int((pace - Double(minutes)) * 60)
        return String(format: "%d'%02d\" /km", minutes, seconds)
    }
}

