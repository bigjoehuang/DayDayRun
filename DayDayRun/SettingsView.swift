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
    @State private var showInvalidInputAlert = false
    @State private var invalidInputMessage = ""
    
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
            .alert("输入无效", isPresented: $showInvalidInputAlert) {
                Button("确定", role: .cancel) { }
            } message: {
                Text(invalidInputMessage)
            }
        }
    }
    
    private func saveSettings() {
        var isValid = true
        var errorMessage = ""
        
        // 解析并验证时间间隔
        if let timeInt = Int(timeInterval.trimmingCharacters(in: .whitespaces)) {
            if timeInt > 0 && timeInt <= 60 {
                settingsStore.settings.timeInterval = timeInt
            } else {
                isValid = false
                errorMessage = "时间间隔必须在1-60分钟之间"
            }
        } else {
            isValid = false
            errorMessage = "时间间隔必须是有效的数字"
        }
        
        // 解析并验证距离间隔
        if isValid {
            if let distanceDouble = Double(distanceInterval.trimmingCharacters(in: .whitespaces)) {
                if distanceDouble > 0 && distanceDouble <= 10.0 {
                    settingsStore.settings.distanceInterval = distanceDouble
                } else {
                    isValid = false
                    errorMessage = "距离间隔必须在0.1-10.0公里之间"
                }
            } else {
                isValid = false
                errorMessage = "距离间隔必须是有效的数字"
            }
        }
        
        if isValid {
            // 保存设置
            settingsStore.save()
            // 关闭页面
            dismiss()
        } else {
            // 显示错误提示
            invalidInputMessage = errorMessage
            showInvalidInputAlert = true
            // 恢复原值
            timeInterval = String(settingsStore.settings.timeInterval)
            distanceInterval = String(format: "%.1f", settingsStore.settings.distanceInterval)
        }
    }
}

#Preview {
    SettingsView(settingsStore: SettingsStore())
}

