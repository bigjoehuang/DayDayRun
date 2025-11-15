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
    
    var body: some View {
        NavigationView {
            VStack(spacing: 30) {
                // 本周跑步统计卡片
                if !recordStore.thisWeekRecords.isEmpty {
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
                
                Text("DayDayRun")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.primary)
                
                Spacer()
                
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
            .navigationTitle("跑步")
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
        }
    }
}

#Preview {
    ContentView()
}
