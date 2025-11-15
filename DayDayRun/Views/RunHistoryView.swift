//
//  RunHistoryView.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import SwiftUI

struct RunHistoryView: View {
    @ObservedObject var recordStore: RunRecordStore
    
    var body: some View {
        List {
            // 统计信息卡片
            if !recordStore.records.isEmpty {
                Section(header: Text("统计")) {
                    VStack(spacing: 16) {
                        HStack(spacing: 30) {
                            VStack(spacing: 4) {
                                Text("\(recordStore.totalRuns)")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.blue)
                                Text("总次数")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            VStack(spacing: 4) {
                                Text(recordStore.formattedTotalDistance())
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.green)
                                Text("总距离")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            VStack(spacing: 4) {
                                Text(recordStore.formattedTotalDuration())
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.orange)
                                Text("总时间")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        
                        if recordStore.averagePace > 0 {
                            Divider()
                            
                            HStack {
                                Text("平均配速")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(recordStore.formattedAveragePace())
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            
            // 记录列表
            if recordStore.records.isEmpty {
                VStack(spacing: 20) {
                    Image(systemName: "figure.run.circle")
                        .font(.system(size: 60))
                        .foregroundColor(.gray)
                    Text("还没有跑步记录")
                        .font(.headline)
                        .foregroundColor(.gray)
                    Text("开始你的第一次跑步吧！")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
                .listRowSeparator(.hidden)
            } else {
                ForEach(Array(recordStore.records.enumerated()), id: \.element.id) { index, record in
                    NavigationLink(destination: RunDetailView(record: record)) {
                        RunRecordRow(record: record, runNumber: recordStore.records.count - index)
                    }
                }
                .onDelete(perform: deleteRecords)
            }
        }
        .navigationTitle("跑步记录")
        .toolbar {
            if !recordStore.records.isEmpty {
                EditButton()
            }
        }
    }
    
    private func deleteRecords(at offsets: IndexSet) {
        for index in offsets {
            recordStore.deleteRecord(recordStore.records[index])
        }
    }
}

struct RunRecordRow: View {
    let record: RunRecord
    let runNumber: Int // 第几次跑步
    
    var body: some View {
        HStack(spacing: 16) {
            // 次数标识
            VStack {
                Text("#\(runNumber)")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Color.blue)
                    .clipShape(Circle())
            }
            .frame(width: 50)
            
            VStack(alignment: .leading, spacing: 6) {
                // 日期和次数
                HStack {
                    Text(formatDate(record.date))
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Text("第\(runNumber)次")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(.systemGray5))
                        .cornerRadius(8)
                }
                
                // 距离和耗时
                HStack(spacing: 16) {
                    Label(formatDistance(record.distance), systemImage: "figure.run")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Label(formatTime(record.duration), systemImage: "clock")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                // 配速
                if record.averagePace > 0 {
                    Label("配速: \(formatPace(record.averagePace))", systemImage: "speedometer")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // 步频
                if record.averageCadence > 0 {
                    Label("步频: \(max(0, record.averageCadence)) 步/分钟", systemImage: "figure.run")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.gray)
        }
        .padding(.vertical, 8)
    }
    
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
            return String(format: "%d时%d分%d秒", hours, minutes, seconds)
        } else if minutes > 0 {
            return String(format: "%d分%d秒", minutes, seconds)
        } else {
            return String(format: "%d秒", seconds)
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
    NavigationView {
        RunHistoryView(recordStore: RunRecordStore())
    }
}

