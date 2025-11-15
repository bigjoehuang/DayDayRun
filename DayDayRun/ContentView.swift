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
                    runManager.reset()
                    showRunningView = true
                }) {
                    Text("开始跑步")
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
