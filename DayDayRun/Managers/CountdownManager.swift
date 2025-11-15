//
//  CountdownManager.swift
//  DayDayRun
//
//  倒计时管理
//

import Foundation

protocol CountdownManagerDelegate: AnyObject {
    func countdownDidUpdate(_ number: Int)
    func countdownDidFinish()
    func shouldSpeak(_ text: String)
    func shouldVibrate()
}

class CountdownManager {
    weak var delegate: CountdownManagerDelegate?
    
    private var countdownTimer: Timer?
    private var countdownNumber: Int = 3
    
    func startCountdown() {
        countdownNumber = 3 // 从3开始显示
        
        // 如果开启语音播报，立即播报"3"
        delegate?.shouldSpeak("3")
        delegate?.countdownDidUpdate(countdownNumber)
        
        // 每秒倒数一次，严格按照每秒触发
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            
            self.countdownNumber -= 1
            
            if self.countdownNumber == 2 {
                // 显示"2"，如果开启语音播报，播报"2"
                self.delegate?.shouldSpeak("2")
                self.delegate?.countdownDidUpdate(self.countdownNumber)
            } else if self.countdownNumber == 1 {
                // 显示"1"，如果开启语音播报，播报"1"
                self.delegate?.shouldSpeak("1")
                self.delegate?.countdownDidUpdate(self.countdownNumber)
            } else if self.countdownNumber == 0 {
                // 显示"0"（瞬间），如果开启语音播报，播报"开始"并震动
                self.delegate?.shouldSpeak("开始")
                self.delegate?.shouldVibrate()
                self.delegate?.countdownDidUpdate(self.countdownNumber)
            } else if self.countdownNumber < 0 {
                // 倒数完成，开始真正的跑步
                timer.invalidate()
                self.countdownTimer = nil
                self.delegate?.countdownDidFinish()
            }
        }
        // 将倒计时Timer也添加到common RunLoop模式
        if let countdownTimer = countdownTimer {
            RunLoop.current.add(countdownTimer, forMode: .common)
        }
    }
    
    func cancel() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        countdownNumber = 3
    }
}

