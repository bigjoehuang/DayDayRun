//
//  RunRecordStore.swift
//  DayDayRun
//
//  Created by h joe on 2025/11/15.
//

import Foundation

class RunRecordStore: ObservableObject {
    @Published var records: [RunRecord] = []
    
    private let saveKey = "RunRecords"
    
    init() {
        loadRecords()
    }
    
    func addRecord(_ record: RunRecord) {
        records.insert(record, at: 0) // 最新的记录放在最前面
        saveRecords()
    }
    
    func deleteRecord(_ record: RunRecord) {
        records.removeAll { $0.id == record.id }
        saveRecords()
    }
    
    private func saveRecords() {
        if let encoded = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }
    
    private func loadRecords() {
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode([RunRecord].self, from: data) {
            records = decoded
        }
    }
}

