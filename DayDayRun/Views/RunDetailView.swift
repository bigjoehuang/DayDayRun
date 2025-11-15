//
//  RunDetailView.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import SwiftUI

struct RunDetailView: View {
    let record: RunRecord
    
    var body: some View {
        ScrollView {
            VStack(spacing: 30) {
                // 地图轨迹
                if !record.coordinates.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("跑步路线")
                            .font(.headline)
                            .foregroundColor(.secondary)
                            .padding(.horizontal)
                        
                        RunMapView(coordinates: record.coordinates)
                            .frame(height: 300)
                            .cornerRadius(12)
                            .padding(.horizontal)
                    }
                }
                // 日期和时间
                VStack(spacing: 8) {
                    Text("跑步日期")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    Text(formatDate(record.date))
                        .font(.title2)
                        .foregroundColor(.primary)
                    Text(formatTime(record.date))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                
                // 距离
                VStack(spacing: 12) {
                    Image(systemName: "figure.run")
                        .font(.system(size: 40))
                        .foregroundColor(.blue)
                    Text("距离")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    Text(formatDistance(record.distance))
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                
                // 耗时
                VStack(spacing: 12) {
                    Image(systemName: "clock")
                        .font(.system(size: 40))
                        .foregroundColor(.green)
                    Text("耗时")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    Text(formatDuration(record.duration))
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                
                // 平均配速
                if record.averagePace > 0 {
                    VStack(spacing: 12) {
                        Image(systemName: "speedometer")
                            .font(.system(size: 40))
                            .foregroundColor(.orange)
                        Text("平均配速")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Text(formatPace(record.averagePace))
                            .font(.system(size: 36, weight: .semibold, design: .rounded))
                            .foregroundColor(.primary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
                
                // 平均步频
                if record.averageCadence > 0 {
                    VStack(spacing: 12) {
                        Image(systemName: "figure.run")
                            .font(.system(size: 40))
                            .foregroundColor(.blue)
                        Text("平均步频")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Text("\(max(0, record.averageCadence))")
                            .font(.system(size: 36, weight: .semibold, design: .rounded))
                            .foregroundColor(.primary)
                        Text("步/分钟")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
                
                // 其他统计信息
                HStack(spacing: 20) {
                    VStack(spacing: 8) {
                        Text("平均速度")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        if record.duration > 0 {
                            let speed = record.distance / (record.duration / 3600.0) // 公里/小时
                            Text(String(format: "%.1f 公里/小时", speed))
                                .font(.headline)
                                .foregroundColor(.primary)
                        } else {
                            Text("--")
                                .font(.headline)
                                .foregroundColor(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    
                    VStack(spacing: 8) {
                        Text("总步数（估算）")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        // 假设平均步长0.7米
                        let safeDistance = max(0, record.distance)
                        let steps = Int(safeDistance * 1000 / 0.7)
                        Text("\(max(0, steps)) 步")
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
            }
            .padding()
        }
        .navigationTitle("跑步详情")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: date)
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: date)
    }
    
    private func formatDistance(_ distance: Double) -> String {
        return RunMetricsFormatter.formattedDistanceForStatistics(distance)
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) / 60 % 60
        let seconds = Int(duration) % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    private func formatPace(_ pace: Double) -> String {
        return RunMetricsFormatter.formattedPace(pace)
    }
}

#Preview {
    NavigationView {
        RunDetailView(record: RunRecord(
            duration: 1800,
            distance: 5.2,
            averagePace: 5.77,
            coordinates: []
        ))
    }
}

