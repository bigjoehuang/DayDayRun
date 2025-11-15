//
//  VoiceAnnouncementManager.swift
//  DayDayRun
//
//  语音播报管理
//

import Foundation
import AVFoundation
import AVFAudio
import UIKit

protocol VoiceAnnouncementDelegate: AnyObject {
    func shouldAnnounceTime() -> Bool
    func shouldAnnounceDistance() -> Bool
    func getElapsedTime() -> TimeInterval
    func getDistance() -> Double
    func getTimeInterval() -> Int
    func getDistanceInterval() -> Double
}

class VoiceAnnouncementManager: NSObject, AVSpeechSynthesizerDelegate {
    weak var delegate: VoiceAnnouncementDelegate?
    
    // 语音播报（延迟初始化，避免启动时阻塞）
    private lazy var speechSynthesizer: AVSpeechSynthesizer = {
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.delegate = self
        return synthesizer
    }()
    
    private var lastAnnouncedTime: TimeInterval = 0 // 上次播报的时间点（秒）
    private var lastAnnouncedDistance: Double = 0 // 上次播报的距离点（公里）
    private var interruptedUtterance: AVSpeechUtterance? // 被中断的播报内容
    
    private let hapticFeedback: HapticFeedbackManager
    
    init(hapticFeedback: HapticFeedbackManager) {
        self.hapticFeedback = hapticFeedback
        super.init()
        setupAudioSession()
        setupAudioInterruptionNotifications()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    private func setupAudioSession() {
        // 延迟初始化音频会话，避免启动时阻塞
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            do {
                // 配置音频会话，允许语音播报与音乐/其他音频混合播放
                let audioSession = AVAudioSession.sharedInstance()
                try audioSession.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers, .duckOthers])
                try audioSession.setActive(true)
            } catch {
                print("音频会话配置失败: \(error.localizedDescription)")
            }
        }
    }
    
    private func setupAudioInterruptionNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAudioInterruption),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
    }
    
    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }
        
        switch type {
        case .began:
            // 音频中断开始（如电话、通知等）
            break
        case .ended:
            // 音频中断结束
            if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume) {
                    // 如果应该恢复，重新播报被中断的内容
                    if let utterance = interruptedUtterance {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                            self?.speechSynthesizer.speak(utterance)
                            self?.interruptedUtterance = nil
                        }
                    }
                }
            }
        @unknown default:
            break
        }
    }
    
    func checkAndAnnounce() {
        guard let delegate = delegate else { return }
        
        let elapsedTime = delegate.getElapsedTime()
        let distance = delegate.getDistance()
        
        // 避免在刚开始跑步时立即播报（至少需要跑10秒或0.01公里）
        let minTimeForAnnouncement: TimeInterval = 10.0 // 至少10秒
        let minDistanceForAnnouncement: Double = 0.01 // 至少0.01公里（10米）
        
        // 检查时间播报（每X分钟）
        let timeIntervalSeconds = Double(delegate.getTimeInterval()) * 60.0
        if elapsedTime >= minTimeForAnnouncement && elapsedTime - lastAnnouncedTime >= timeIntervalSeconds {
            if delegate.shouldAnnounceTime() {
                announceTime(elapsedTime: elapsedTime)
            } else {
                hapticFeedback.vibrate()
            }
            lastAnnouncedTime = elapsedTime
        }
        
        // 检查距离播报（每Y公里）
        if distance >= minDistanceForAnnouncement && distance - lastAnnouncedDistance >= delegate.getDistanceInterval() {
            if delegate.shouldAnnounceDistance() {
                announceDistance(elapsedTime: elapsedTime, distance: distance)
            } else {
                hapticFeedback.vibrate()
            }
            lastAnnouncedDistance = distance
        }
    }
    
    private func announceTime(elapsedTime: TimeInterval) {
        let hours = Int(elapsedTime) / 3600
        let minutes = (Int(elapsedTime) % 3600) / 60
        
        var announcement = ""
        if hours > 0 {
            announcement = "已经跑了\(hours)小时\(minutes)分钟"
        } else {
            announcement = "已经跑了\(minutes)分钟"
        }
        
        speak(announcement)
        hapticFeedback.vibrate()
    }
    
    private func announceDistance(elapsedTime: TimeInterval, distance: Double) {
        let hours = Int(elapsedTime) / 3600
        let minutes = (Int(elapsedTime) % 3600) / 60
        let seconds = Int(elapsedTime) % 60
        
        var timeString = ""
        if hours > 0 {
            timeString = "\(hours)小时\(minutes)分钟"
        } else if minutes > 0 {
            timeString = "\(minutes)分钟\(seconds)秒"
        } else {
            timeString = "\(seconds)秒"
        }
        
        // 统一使用公里显示（保留2位小数）
        let distanceString = String(format: "%.2f公里", distance)
        
        let announcement = "已经跑了\(distanceString)，耗时\(timeString)"
        speak(announcement)
        hapticFeedback.vibrate()
    }
    
    func speak(_ text: String) {
        // 延迟初始化语音合成器（避免启动时阻塞）
        _ = speechSynthesizer // 触发懒加载
        
        // 确保音频会话已激活（在主线程异步执行，避免阻塞）
        DispatchQueue.main.async {
            do {
                try AVAudioSession.sharedInstance().setActive(true)
            } catch {
                print("激活音频会话失败: \(error.localizedDescription)")
            }
        }
        
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = 0.5 // 语速（0.0-1.0）
        utterance.volume = 1.0 // 音量（0.0-1.0）
        utterance.pitchMultiplier = 1.0 // 音调
        
        // 确保在播放前停止之前的播报（避免重叠）
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
        
        // 保存当前utterance，以便中断后恢复
        interruptedUtterance = utterance
        speechSynthesizer.speak(utterance)
    }
    
    func reset() {
        lastAnnouncedTime = 0
        lastAnnouncedDistance = 0
        // 如果语音合成器已初始化，停止播报
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
    }
    
    // MARK: - AVSpeechSynthesizerDelegate
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        // 播报被取消（可能是中断）
        interruptedUtterance = utterance
    }
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        // 播报完成，清除中断标记
        if interruptedUtterance == utterance {
            interruptedUtterance = nil
        }
    }
}

