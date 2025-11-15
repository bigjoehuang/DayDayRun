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
    
    @State private var timeInterval: String
    @State private var distanceInterval: String
    
    init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
        _timeInterval = State(initialValue: String(settingsStore.settings.timeInterval))
        _distanceInterval = State(initialValue: String(format: "%.1f", settingsStore.settings.distanceInterval))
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
                    HStack {
                        Text("时间间隔")
                        Spacer()
                        TextField("分钟", text: $timeInterval)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 100)
                        Text("分钟")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("距离间隔")
                        Spacer()
                        TextField("公里", text: $distanceInterval)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 100)
                        Text("公里")
                            .foregroundColor(.secondary)
                    }
                }
                
                Section(footer: Text("时间间隔：每X分钟播报一次已跑时间\n距离间隔：每Y公里播报一次已跑距离和耗时")) {
                    EmptyView()
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") {
                        saveSettings()
                    }
                }
            }
        }
    }
    
    private func saveSettings() {
        // 解析并验证时间间隔
        if let timeInt = Int(timeInterval), timeInt > 0 {
            settingsStore.settings.timeInterval = timeInt
        } else {
            // 如果输入无效，恢复原值
            timeInterval = String(settingsStore.settings.timeInterval)
        }
        
        // 解析并验证距离间隔
        if let distanceDouble = Double(distanceInterval), distanceDouble > 0 {
            settingsStore.settings.distanceInterval = distanceDouble
        } else {
            // 如果输入无效，恢复原值
            distanceInterval = String(format: "%.1f", settingsStore.settings.distanceInterval)
        }
        
        // 保存设置
        settingsStore.save()
        
        // 关闭页面
        dismiss()
    }
}

#Preview {
    SettingsView(settingsStore: SettingsStore())
}

