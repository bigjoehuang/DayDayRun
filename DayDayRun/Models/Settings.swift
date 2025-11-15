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
    var gpsSamplingInterval: Int // GPS采样时间间隔（秒）
    var enableSimulationMode: Bool // 是否开启模拟模式（用于测试）
    var testScenario: String // 测试场景（TestScenario的rawValue）
    
    init(timeInterval: Int = 30, distanceInterval: Double = 1.0, enableVoiceAnnouncement: Bool = true, enableCountdown: Bool = true, gpsSamplingInterval: Int = 5, enableSimulationMode: Bool = false, testScenario: String = TestScenario.normal.rawValue) {
        self.timeInterval = timeInterval
        self.distanceInterval = distanceInterval
        self.enableVoiceAnnouncement = enableVoiceAnnouncement
        self.enableCountdown = enableCountdown
        self.gpsSamplingInterval = gpsSamplingInterval
        self.enableSimulationMode = enableSimulationMode
        self.testScenario = testScenario
    }
}

class SettingsStore: ObservableObject {
    @Published var settings: RunSettings
    
    private let saveKey = "RunSettings"
    
    init() {
        // 先设置默认值，避免启动时阻塞
        self.settings = RunSettings()
        // 异步加载设置，避免启动时阻塞
        DispatchQueue.main.async { [weak self] in
            if let data = UserDefaults.standard.data(forKey: self?.saveKey ?? "RunSettings"),
               let decoded = try? JSONDecoder().decode(RunSettings.self, from: data) {
                self?.settings = decoded
            }
        }
    }
    
    func save() {
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }
}

