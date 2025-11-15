//
//  HapticFeedbackManager.swift
//  DayDayRun
//
//  震动反馈管理
//

import UIKit

class HapticFeedbackManager {
    // 震动反馈（延迟初始化）
    private lazy var impactFeedback: UIImpactFeedbackGenerator = {
        let feedback = UIImpactFeedbackGenerator(style: .heavy)
        feedback.prepare()
        return feedback
    }()
    
    func vibrate() {
        impactFeedback.impactOccurred()
        // 准备下一次震动（提高响应速度）
        impactFeedback.prepare()
    }
}

