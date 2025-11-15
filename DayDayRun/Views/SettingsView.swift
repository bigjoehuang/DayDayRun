//
//  SettingsView.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import SwiftUI

struct SettingsView: View {
    @ObservedObject var settingsStore: SettingsStore
    @Environment(\.dismiss) var dismiss
    
    // 时间间隔选项（分钟）
    private let timeIntervalOptions: [Int] = [1, 10, 30, 60]
    private let timeIntervalLabels: [String] = ["每分钟", "每10分钟", "每30分钟", "每小时"]
    
    // 距离间隔选项（公里）
    private let distanceIntervalOptions: [Double] = [0.1, 0.5, 1.0]
    private let distanceIntervalLabels: [String] = ["每0.1公里", "每0.5公里", "每公里"]
    
    // GPS采样间隔选项（秒）
    private let gpsSamplingIntervalOptions: [Int] = [1, 5, 10, 20, 30, 60]
    private let gpsSamplingIntervalLabels: [String] = ["1秒", "5秒", "10秒", "20秒", "30秒", "1分钟"]
    
    @State private var selectedTimeIntervalIndex: Int
    @State private var selectedDistanceIntervalIndex: Int
    @State private var selectedGpsSamplingIntervalIndex: Int
    
    init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
        
        // 初始化时间间隔选择索引
        let timeOptions: [Int] = [1, 10, 30, 60]
        let currentTimeInterval = settingsStore.settings.timeInterval
        let timeIndex = timeOptions.firstIndex(of: currentTimeInterval) ?? 0
        _selectedTimeIntervalIndex = State(initialValue: timeIndex)
        
        // 初始化距离间隔选择索引
        let distanceOptions: [Double] = [0.1, 0.5, 1.0]
        let currentDistanceInterval = settingsStore.settings.distanceInterval
        let distanceIndex = distanceOptions.firstIndex(where: { abs($0 - currentDistanceInterval) < 0.01 }) ?? 2
        _selectedDistanceIntervalIndex = State(initialValue: distanceIndex)
        
        // 初始化GPS采样间隔选择索引
        let gpsOptions: [Int] = [1, 5, 10, 20, 30, 60]
        let currentGpsInterval = settingsStore.settings.gpsSamplingInterval
        let gpsIndex = gpsOptions.firstIndex(of: currentGpsInterval) ?? 1 // 默认5秒
        _selectedGpsSamplingIntervalIndex = State(initialValue: gpsIndex)
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("基本设置")) {
                    Toggle("开启语音播报", isOn: Binding(
                        get: { settingsStore.settings.enableVoiceAnnouncement },
                        set: { newValue in
                            settingsStore.settings.enableVoiceAnnouncement = newValue
                            settingsStore.save()
                        }
                    ))
                    
                    Toggle("跑步开始倒计时", isOn: Binding(
                        get: { settingsStore.settings.enableCountdown },
                        set: { newValue in
                            settingsStore.settings.enableCountdown = newValue
                            settingsStore.save()
                        }
                    ))
                }
                
                Section(header: Text("语音播报设置")) {
                    Picker("时间间隔", selection: $selectedTimeIntervalIndex) {
                        ForEach(0..<timeIntervalLabels.count, id: \.self) { index in
                            Text(timeIntervalLabels[index]).tag(index)
                        }
                    }
                    .onChange(of: selectedTimeIntervalIndex) { newIndex in
                        settingsStore.settings.timeInterval = timeIntervalOptions[newIndex]
                        settingsStore.save()
                    }
                    
                    Picker("距离间隔", selection: $selectedDistanceIntervalIndex) {
                        ForEach(0..<distanceIntervalLabels.count, id: \.self) { index in
                            Text(distanceIntervalLabels[index]).tag(index)
                        }
                    }
                    .onChange(of: selectedDistanceIntervalIndex) { newIndex in
                        settingsStore.settings.distanceInterval = distanceIntervalOptions[newIndex]
                        settingsStore.save()
                    }
                }
                
                Section(header: Text("GPS设置")) {
                    Picker("GPS采样间隔", selection: $selectedGpsSamplingIntervalIndex) {
                        ForEach(0..<gpsSamplingIntervalLabels.count, id: \.self) { index in
                            Text(gpsSamplingIntervalLabels[index]).tag(index)
                        }
                    }
                    .onChange(of: selectedGpsSamplingIntervalIndex) { newIndex in
                        settingsStore.settings.gpsSamplingInterval = gpsSamplingIntervalOptions[newIndex]
                        settingsStore.save()
                    }
                }
                
                Section(header: Text("测试模式（开发用）")) {
                    Toggle("启用模拟模式", isOn: Binding(
                        get: { settingsStore.settings.enableSimulationMode },
                        set: { newValue in
                            settingsStore.settings.enableSimulationMode = newValue
                            settingsStore.save()
                        }
                    ))
                    
                    if settingsStore.settings.enableSimulationMode {
                        Picker("测试场景", selection: Binding(
                            get: {
                                TestScenario.allCases.firstIndex(where: { $0.rawValue == settingsStore.settings.testScenario }) ?? 0
                            },
                            set: { newIndex in
                                settingsStore.settings.testScenario = TestScenario.allCases[newIndex].rawValue
                                settingsStore.save()
                            }
                        )) {
                            ForEach(0..<TestScenario.allCases.count, id: \.self) { index in
                                Text(TestScenario.allCases[index].description).tag(index)
                            }
                        }
                    }
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    SettingsView(settingsStore: SettingsStore())
}

