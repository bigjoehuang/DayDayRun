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
    
    // 格式化距离显示
    static func formattedDistance(_ distance: Double) -> String {
        if distance < 1.0 {
            return String(format: "%.2f", distance * 1000) + " 米"
        } else {
            return String(format: "%.2f", distance) + " 公里"
        }
    }
    
    // 格式化配速显示
    static func formattedPace(_ pace: Double) -> String {
        if pace == 0 {
            return "--:--"
        }
        let minutes = Int(pace)
        let seconds = Int((pace - Double(minutes)) * 60)
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

