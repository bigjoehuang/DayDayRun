//
//  ContentView.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var runManager = RunManager()
    @StateObject private var recordStore = RunRecordStore()
    @StateObject private var settingsStore = SettingsStore()
    @State private var showRunningView = false
    @State private var showSettings = false
    @State private var showLastRecordDetail = false
    @State private var showRestoreAlert = false // 显示恢复提示
    @State private var hasCheckedIncompleteRun = false // 是否已检查未完成的跑步
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 30) {
                    // 最近一次跑步记录卡片（只在未开始或已完成时显示）
                    if let lastRecord = recordStore.lastRecord, 
                       (runManager.state == .notStarted || runManager.state == .finished) {
                        Button(action: {
                            showLastRecordDetail = true
                        }) {
                            VStack(spacing: 12) {
                                HStack {
                                    Text("最近一次跑步")
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    Spacer()
                                    Image(systemName: "clock.fill")
                                        .foregroundColor(.blue)
                                }
                                
                                HStack(spacing: 20) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("日期")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        Text(formatDate(lastRecord.date))
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)
                                    }
                                    
                                    Spacer()
                                    
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text("距离")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        Text(formatDistance(lastRecord.distance))
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.green)
                                    }
                                    
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text("时间")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        Text(formatTime(lastRecord.duration))
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.orange)
                                    }
                                }
                                
                                if lastRecord.averagePace > 0 {
                                    Divider()
                                    
                                    HStack {
                                        Text("配速")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                        Spacer()
                                        Text(formatPace(lastRecord.averagePace))
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)
                                    }
                                }
                                
                                if lastRecord.averageCadence > 0 {
                                    Divider()
                                    
                                    HStack {
                                        Text("步频")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                        Spacer()
                                        Text("\(max(0, lastRecord.averageCadence)) 步/分钟")
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)
                                    }
                                }
                            }
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .padding(.horizontal)
                        .padding(.top)
                    }
                
                // 本周跑步统计卡片（只在未开始或已完成时显示）
                if !recordStore.thisWeekRecords.isEmpty && 
                   (runManager.state == .notStarted || runManager.state == .finished) {
                    VStack(spacing: 12) {
                        HStack {
                            Text("本周统计")
                                .font(.headline)
                                .foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "calendar.badge.clock")
                                .foregroundColor(.blue)
                        }
                        
                        HStack(spacing: 20) {
                            VStack(spacing: 4) {
                                Text("\(recordStore.thisWeekRuns)")
                                    .font(.title3)
                                    .fontWeight(.bold)
                                    .foregroundColor(.blue)
                                Text("次数")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            VStack(spacing: 4) {
                                Text(recordStore.formattedThisWeekDistance())
                                    .font(.title3)
                                    .fontWeight(.bold)
                                    .foregroundColor(.green)
                                Text("距离")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            VStack(spacing: 4) {
                                Text(recordStore.formattedThisWeekDuration())
                                    .font(.title3)
                                    .fontWeight(.bold)
                                    .foregroundColor(.orange)
                                Text("时间")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            if recordStore.thisWeekAveragePace > 0 {
                                VStack(spacing: 4) {
                                    Text(recordStore.formattedThisWeekAveragePace())
                                        .font(.title3)
                                        .fontWeight(.bold)
                                        .foregroundColor(.purple)
                                    Text("配速")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .padding(.horizontal)
                    .padding(.top)
                }
                
                // 如果有正在进行的跑步，显示状态卡片
                if runManager.state == .running || runManager.state == .paused || runManager.state == .countdown {
                    VStack(spacing: 15) {
                        HStack {
                            Image(systemName: runManager.state == .running ? "figure.run" : runManager.state == .paused ? "pause.circle.fill" : "timer")
                                .font(.title2)
                                .foregroundColor(runManager.state == .running ? .green : runManager.state == .paused ? .orange : .blue)
                            
                            Text(runManager.state == .running ? "正在跑步" : runManager.state == .paused ? "已暂停" : "倒计时中")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Spacer()
                        }
                        
                        if runManager.state != .countdown {
                            HStack(spacing: 20) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("耗时")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(runManager.formattedTime(runManager.elapsedTime))
                                        .font(.title3)
                                        .fontWeight(.semibold)
                                }
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("距离")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(runManager.formattedDistance(runManager.distance))
                                        .font(.title3)
                                        .fontWeight(.semibold)
                                }
                                
                                Spacer()
                            }
                        }
                        
                        Button(action: {
                            showRunningView = true
                        }) {
                            Text(runManager.state == .paused ? "继续跑步" : "查看详情")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(runManager.state == .running ? Color.green : runManager.state == .paused ? Color.orange : Color.blue)
                                .cornerRadius(10)
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .padding(.horizontal)
                    .padding(.top)
                }
                
                Spacer()
                
                // 应用标题或图标
                Image(systemName: "figure.run")
                    .font(.system(size: 80))
                    .foregroundColor(.blue)
                
                // Text("DayDayRun")
                //     .font(.system(size: 32, weight: .bold))
                //     .foregroundColor(.primary)
                
                // Spacer()
                
                // 开始跑步按钮
                Button(action: {
                    if runManager.state == .notStarted || runManager.state == .finished {
                        runManager.reset()
                    }
                    showRunningView = true
                }) {
                    Text(runManager.state == .notStarted || runManager.state == .finished ? "开始跑步" : "继续跑步")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(Color.green)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 40)
                .padding(.bottom, 50)
                }
                .padding(.top, 10) // 添加顶部padding，避免被导航栏遮挡
            }
            .navigationTitle("DayDayRun")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 20) {
                        // 设置按钮
                        Button(action: {
                            showSettings = true
                        }) {
                            Image(systemName: "gearshape.fill")
                                .foregroundColor(.blue)
                        }
                        
                        // 记录列表按钮
                        NavigationLink(destination: RunHistoryView(recordStore: recordStore)) {
                            Image(systemName: "list.bullet")
                                .foregroundColor(.blue)
                        }
                    }
                }
            }
            .sheet(isPresented: $showRunningView) {
                NavigationView {
                    RunningView(runManager: runManager, recordStore: recordStore, settingsStore: settingsStore)
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(settingsStore: settingsStore)
            }
            .sheet(isPresented: $showLastRecordDetail) {
                if let lastRecord = recordStore.lastRecord {
                    NavigationView {
                        RunDetailView(record: lastRecord)
                    }
                }
            }
            .onAppear {
                // 注入设置到RunManager
                runManager.settingsStore = settingsStore
                
                // 应用启动时检查是否有未完成的跑步
                if !hasCheckedIncompleteRun {
                    hasCheckedIncompleteRun = true
                    checkIncompleteRun()
                }
            }
            .alert("恢复未完成的跑步", isPresented: $showRestoreAlert) {
                Button("取消", role: .cancel) {
                    // 取消恢复，清除未完成的跑步状态
                    runManager.reset()
                }
                Button("恢复", role: .none) {
                    // 恢复未完成的跑步
                    if runManager.restoreIncompleteRun() {
                        showRunningView = true
                    }
                }
            } message: {
                Text("检测到未完成的跑步记录，是否要恢复？")
            }
        }
    }
    
    private func checkIncompleteRun() {
        // 延迟检查，确保所有初始化完成
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if runManager.hasIncompleteRun() {
                showRestoreAlert = true
            }
        }
    }
    
    // MARK: - 格式化方法
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: date)
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let hours = Int(time) / 3600
        let minutes = Int(time) / 60 % 60
        let seconds = Int(time) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
    
    private func formatDistance(_ distance: Double) -> String {
        return RunMetricsFormatter.formattedDistanceForStatistics(distance)
    }
    
    private func formatPace(_ pace: Double) -> String {
        return RunMetricsFormatter.formattedPace(pace)
    }
}

#Preview {
    ContentView()
}
