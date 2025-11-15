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
                ForEach(recordStore.records) { record in
                    NavigationLink(destination: RunDetailView(record: record)) {
                        RunRecordRow(record: record)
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
    
    var body: some View {
        HStack(spacing: 16) {
            // 日期图标
            VStack {
                Image(systemName: "calendar")
                    .font(.title2)
                    .foregroundColor(.blue)
            }
            .frame(width: 50)
            
            VStack(alignment: .leading, spacing: 6) {
                // 日期
                Text(formatDate(record.date))
                    .font(.headline)
                    .foregroundColor(.primary)
                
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
                    Label("配速: \(formatPace(record.averagePace)) /公里", systemImage: "speedometer")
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
        if distance < 1.0 {
            return String(format: "%.0f 米", distance * 1000)
        } else {
            return String(format: "%.2f 公里", distance)
        }
    }
    
    private func formatPace(_ pace: Double) -> String {
        if pace == 0 {
            return "--:--"
        }
        let minutes = Int(pace)
        let seconds = Int((pace - Double(minutes)) * 60)
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

#Preview {
    NavigationView {
        RunHistoryView(recordStore: RunRecordStore())
    }
}

