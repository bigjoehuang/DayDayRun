//
//  Settings.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import Foundation

struct RunSettings: Codable {
    var timeInterval: Int // 时间播报间隔（分钟）
    var distanceInterval: Double // 距离播报间隔（公里）
    var enableVoiceAnnouncement: Bool // 是否开启语音播报
    var enableCountdown: Bool // 跑步开始是否倒计时
    
    init(timeInterval: Int = 5, distanceInterval: Double = 1.0, enableVoiceAnnouncement: Bool = true, enableCountdown: Bool = true) {
        self.timeInterval = timeInterval
        self.distanceInterval = distanceInterval
        self.enableVoiceAnnouncement = enableVoiceAnnouncement
        self.enableCountdown = enableCountdown
    }
}

class SettingsStore: ObservableObject {
    @Published var settings: RunSettings
    
    private let saveKey = "RunSettings"
    
    init() {
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode(RunSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = RunSettings() // 默认值：5分钟，1公里
        }
    }
    
    func save() {
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }
}

