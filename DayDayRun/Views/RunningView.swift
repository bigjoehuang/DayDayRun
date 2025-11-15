//
//  RunningView.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import SwiftUI

struct RunningView: View {
    @ObservedObject var runManager: RunManager
    @ObservedObject var recordStore: RunRecordStore
    @ObservedObject var settingsStore: SettingsStore
    @Environment(\.dismiss) var dismiss
    @State private var showBackConfirmation = false // 返回确认对话框
    @State private var wasRunningBeforeEnd = false // 记录点击结束按钮前的状态（用于返回逻辑）
    @State private var isEndButtonPressed = false // 结束按钮是否被按下
    @State private var endButtonProgress: Double = 0.0 // 结束按钮进度（0.0-1.0）
    @State private var endButtonTimer: Timer? // 结束按钮倒计时定时器
    @State private var showEndButtonToast = false // 显示结束按钮提示
    @State private var showSettings = false // 显示设置页面
    @State private var showLocationPermissionAlert = false // 显示位置权限提示
    @State private var showLocationServicesAlert = false // 显示位置服务提示
    @State private var showSaveFailedAlert = false // 显示保存失败提示
    @State private var saveFailedReason = "" // 保存失败的原因
    @State private var pendingRecord: RunRecord? // 待保存的记录（不满足条件）
    
    var body: some View {
        ZStack {
            // 背景色
            Color.black
                .ignoresSafeArea()
            
            if runManager.state == .countdown {
                // 倒数界面
                VStack {
                    Spacer()
                    Text("\(runManager.countdownNumber)")
                        .font(.system(size: 200, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .scaleEffect(1.0)
                        .animation(.easeInOut(duration: 0.3), value: runManager.countdownNumber)
                    Spacer()
                }
            } else {
                // 正常跑步界面
                ScrollView {
                    VStack(spacing: 25) {
                        // 暂停状态提示（醒目显示，可点击恢复）
                        if runManager.state == .paused {
                            Button(action: {
                                runManager.resumeRun()
                            }) {
                                HStack(spacing: 8) {
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 24))
                                        .foregroundColor(.orange)
                                    Text("已暂停")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(.orange)
                                }
                                .padding(.horizontal, 24)
                                .padding(.vertical, 14)
                                .background(
                                    RoundedRectangle(cornerRadius: 30)
                                        .fill(Color.orange.opacity(0.25))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 30)
                                                .stroke(Color.orange, lineWidth: 2.5)
                                        )
                                )
                                .shadow(color: Color.orange.opacity(0.3), radius: 8, x: 0, y: 4)
                            }
                            .padding(.top, 20)
                            .transition(.scale.combined(with: .opacity))
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: runManager.state)
                        }
                        
                        // 已跑公里数（放在最上面）
                        VStack(spacing: 8) {
                            Text("距离")
                                .font(.system(size: 16))
                                .foregroundColor(.gray)
                            Text(runManager.formattedDistance(runManager.distance))
                                .font(.system(size: 48, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                        .padding(.top, runManager.state == .paused ? 10 : 20)
                        
                        // 耗时显示
                        VStack(spacing: 8) {
                            Text("耗时")
                                .font(.system(size: 16))
                                .foregroundColor(.gray)
                            Text(runManager.formattedTime(runManager.elapsedTime))
                                .font(.system(size: 64, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                        
                        // 当前配速
                        VStack(spacing: 8) {
                            Text("配速")
                                .font(.system(size: 16))
                                .foregroundColor(.gray)
                            Text(runManager.formattedPace(runManager.pace))
                                .font(.system(size: 28, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                        }
                        
                        // 当前步频
                        VStack(spacing: 8) {
                            Text("步频")
                                .font(.system(size: 16))
                                .foregroundColor(.gray)
                            Text("\(max(0, runManager.cadence))")
                                .font(.system(size: 28, weight: .semibold, design: .rounded))
                                .foregroundColor(.white)
                            Text("步/分钟")
                                .font(.system(size: 12))
                                .foregroundColor(.gray)
                        }
                        
                        // 控制按钮
                        HStack(spacing: 30) {
                            // 暂停/继续按钮
                            Button(action: {
                                if runManager.state == .running {
                                    runManager.pauseRun()
                                } else if runManager.state == .paused {
                                    runManager.resumeRun()
                                }
                            }) {
                                Image(systemName: runManager.state == .running ? "pause.fill" : "play.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(.white)
                                    .frame(width: 70, height: 70)
                                    .background(Color.orange)
                                    .clipShape(Circle())
                            }
                            
                            // 结束按钮（长按3秒）
                            ZStack {
                                // 进度环
                                Circle()
                                    .stroke(Color.red.opacity(0.3), lineWidth: 4)
                                    .frame(width: 70, height: 70)
                                
                                // 进度填充
                                Circle()
                                    .trim(from: 0, to: endButtonProgress)
                                    .stroke(Color.red, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                    .frame(width: 70, height: 70)
                                    .rotationEffect(.degrees(-90))
                                    .animation(.linear(duration: 0.1), value: endButtonProgress)
                                
                                // 按钮
                                Button(action: {
                                    // 点击时显示toast提示
                                    showEndButtonToast = true
                                    // 2秒后自动隐藏
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                        showEndButtonToast = false
                                    }
                                }) {
                                    Image(systemName: "stop.fill")
                                        .font(.system(size: 24))
                                        .foregroundColor(.white)
                                        .frame(width: 70, height: 70)
                                        .background(Color.red)
                                        .clipShape(Circle())
                                }
                                .simultaneousGesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { _ in
                                            // 开始长按时隐藏toast
                                            showEndButtonToast = false
                                            if !isEndButtonPressed {
                                                startEndButtonCountdown()
                                            }
                                        }
                                        .onEnded { _ in
                                            cancelEndButtonCountdown()
                                        }
                                )
                            }
                        }
                        .padding(.top, 20)
                        .padding(.bottom, 50)
                    }
                    .padding()
                }
            }
            
            // Toast提示
            if showEndButtonToast {
                VStack {
                    Spacer()
                    Text("长按结束跑步")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 25)
                                .fill(Color.black.opacity(0.7))
                        )
                        .padding(.bottom, 100)
                }
                .transition(.opacity.combined(with: .scale))
                .animation(.easeInOut(duration: 0.2), value: showEndButtonToast)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                // 倒数状态下不显示设置按钮
                if runManager.state != .countdown {
                    Button(action: {
                        showSettings = true
                    }) {
                        Image(systemName: "gearshape.fill")
                            .foregroundColor(.white)
                    }
                }
            }
            ToolbarItem(placement: .navigationBarLeading) {
                // 倒数状态下不显示返回按钮
                if runManager.state != .countdown {
                    Button(action: {
                        // 如果是暂停状态，直接返回，不需要拦截
                        if runManager.state == .paused {
                            dismiss()
                        } else if runManager.state == .running {
                            // 如果是跑步中状态，且有数据，提示是否保存
                            if runManager.distance > 0 || runManager.elapsedTime > 0 {
                                // 记录当前状态，用于取消时恢复
                                wasRunningBeforeEnd = true
                                runManager.pauseRun()
                                showBackConfirmation = true
                            } else {
                                // 没有数据，直接返回
                                dismiss()
                            }
                        } else {
                            // 其他状态，直接返回
                            dismiss()
                        }
                    }) {
                        HStack {
                            Image(systemName: "chevron.left")
                            Text("返回")
                        }
                        .foregroundColor(.white)
                    }
                }
            }
        }
        .onAppear {
            // 注入设置到RunManager
            runManager.settingsStore = settingsStore
            if runManager.state == .notStarted {
                runManager.startRun()
            }
        }
        .onChange(of: runManager.locationPermissionDenied) { denied in
            if denied {
                showLocationPermissionAlert = true
            }
        }
        .onChange(of: runManager.locationServicesDisabled) { disabled in
            if disabled {
                showLocationServicesAlert = true
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(settingsStore: settingsStore)
        }
        .alert("返回主界面", isPresented: $showBackConfirmation) {
            // Button("继续跑步") {
            //     // 如果之前是跑步状态，恢复跑步
            //     if wasRunningBeforeEnd {
            //         runManager.resumeRun()
            //     }
            // }
            Button("保存") {
                // 保存记录
                let record = RunRecord(from: runManager)
                let result = recordStore.addRecord(record)
                
                switch result {
                case .success:
                    // 保存成功，重置并返回
                    runManager.reset()
                    dismiss()
                case .failed(let reason, let failedRecord):
                    // 保存失败，显示提示
                    saveFailedReason = reason
                    pendingRecord = failedRecord
                    showSaveFailedAlert = true
                }
            }
            Button("不保存", role: .destructive) {
                runManager.reset()
                dismiss()
            }
        } message: {
            Text("您有未完成的跑步记录，是否要保存？")
        }
        .alert("需要位置权限", isPresented: $showLocationPermissionAlert) {
            Button("取消", role: .cancel) {
                runManager.locationPermissionDenied = false
            }
            Button("去设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
                runManager.locationPermissionDenied = false
            }
        } message: {
            Text("需要位置权限才能记录跑步路线和准确距离。请在设置中开启位置权限。")
        }
        .alert("位置服务未开启", isPresented: $showLocationServicesAlert) {
            Button("确定", role: .cancel) {
                runManager.locationServicesDisabled = false
            }
        } message: {
            Text("请在系统设置中开启位置服务，才能使用GPS功能记录跑步路线。")
        }
        .alert("记录保存失败", isPresented: $showSaveFailedAlert) {
            Button("不保存", role: .cancel) {
                // 取消保存，直接返回
                runManager.reset()
                dismiss()
            }
            Button("要保存", role: .destructive) {
                // 强制保存记录
                if let record = pendingRecord {
                    recordStore.addRecord(record, forceSave: true)
                }
                runManager.reset()
                dismiss()
            }
        } message: {
            Text("本次跑步记录不满足保存条件：\n\n\(saveFailedReason)\n\n是否要强制保存？")
        }
        .onDisappear {
            // 视图消失时清理定时器
            endButtonTimer?.invalidate()
            endButtonTimer = nil
        }
    }
    
    // MARK: - 结束按钮长按逻辑
    
    private func startEndButtonCountdown() {
        isEndButtonPressed = true
        endButtonProgress = 0.0
        
        // 注意：不在长按开始时暂停，只在达到3秒后结束
        // 这样用户可以随时松开取消，不会影响跑步状态
        
        // 创建定时器，每0.1秒更新一次进度
        let totalDuration: TimeInterval = 1.0
        let updateInterval: TimeInterval = 0.1 // 每0.1秒更新一次
        var elapsedTime: TimeInterval = 0.0
        
        endButtonTimer = Timer.scheduledTimer(withTimeInterval: updateInterval, repeats: true) { timer in
            elapsedTime += updateInterval
            let progress = min(elapsedTime / totalDuration, 1.0)
            
            // 在主线程更新UI状态
            DispatchQueue.main.async {
                endButtonProgress = progress
            }
            
            // 达到3秒，结束跑步
            if elapsedTime >= totalDuration {
                timer.invalidate()
                DispatchQueue.main.async {
                    endButtonTimer = nil
                    isEndButtonPressed = false
                    endButtonProgress = 0.0
                    endRun()
                }
            }
        }
        
        if let timer = endButtonTimer {
            RunLoop.current.add(timer, forMode: .common)
        }
    }
    
    private func cancelEndButtonCountdown() {
        endButtonTimer?.invalidate()
        endButtonTimer = nil
        isEndButtonPressed = false
        endButtonProgress = 0.0
        
        // 取消倒计时时不需要恢复跑步状态，因为从未暂停过
    }
    
    private func endRun() {
        runManager.endRun()
        // 保存记录
        let record = RunRecord(from: runManager)
        let result = recordStore.addRecord(record)
        
        switch result {
        case .success:
            // 保存成功，重置并返回
            runManager.reset()
            dismiss()
        case .failed(let reason, let failedRecord):
            // 保存失败，显示提示
            saveFailedReason = reason
            pendingRecord = failedRecord
            showSaveFailedAlert = true
        }
    }
}

#Preview {
    NavigationView {
        RunningView(runManager: RunManager(), recordStore: RunRecordStore(), settingsStore: SettingsStore())
    }
}

