# DayDayRun 设计文档

## 1. 项目概述

DayDayRun 是一个 iOS 跑步记录应用，提供实时跑步数据追踪、GPS轨迹记录、语音播报、步频检测等功能。

### 1.1 核心功能
- 实时跑步数据追踪（时间、距离、配速、步频）
- GPS轨迹记录与地图展示
- 语音播报（时间/距离间隔、GPS信号弱提示）
- 倒计时功能
- 跑步记录保存与统计
- 步频检测（使用陀螺仪）

---

## 2. 数据模型

### 2.1 RunRecord（跑步记录）
```swift
struct RunRecord {
    let id: UUID
    let date: Date                    // 跑步日期
    let duration: TimeInterval        // 总耗时（秒）
    let distance: Double              // 距离（公里）
    let averagePace: Double           // 平均配速（分钟/公里）
    let averageCadence: Int           // 平均步频（步/分钟）
    let coordinates: [LocationCoordinate] // GPS轨迹点
}
```

### 2.2 LocationCoordinate（GPS坐标点）
```swift
struct LocationCoordinate {
    let id: UUID
    let latitude: Double
    let longitude: Double
    let timestamp: Date
}
```

### 2.3 RunSettings（用户设置）
```swift
struct RunSettings {
    var timeInterval: Int              // 时间播报间隔（分钟）：1, 10, 30, 60
    var distanceInterval: Double       // 距离播报间隔（公里）：0.1, 0.5, 1.0
    var enableVoiceAnnouncement: Bool // 是否开启语音播报
    var enableCountdown: Bool         // 跑步开始是否倒计时
    var gpsSamplingInterval: Int      // GPS采样时间间隔（秒）：1, 5, 10, 20, 30, 60
}
```

### 2.4 RunState（跑步状态）
```swift
enum RunState {
    case notStarted    // 未开始
    case countdown    // 倒计时中
    case running      // 跑步中
    case paused       // 已暂停
    case finished     // 已完成
}
```

---

## 3. 核心功能模块

### 3.1 RunManager（跑步管理器）
**职责**：协调所有功能模块，管理跑步状态和实时数据

**主要属性**：
- `state: RunState` - 当前跑步状态
- `elapsedTime: TimeInterval` - 已用时间（秒）
- `distance: Double` - 已跑距离（公里）
- `pace: Double` - 当前配速（分钟/公里）
- `cadence: Int` - 当前步频（步/分钟）
- `locationCoordinates: [LocationCoordinate]` - GPS轨迹点

**主要方法**：
- `startRun()` - 开始跑步（根据设置决定是否倒计时）
- `pauseRun()` - 暂停跑步
- `resumeRun()` - 恢复跑步
- `endRun()` - 结束跑步
- `reset()` - 重置所有数据

**状态转换流程**：
```
notStarted → (startRun) → countdown/running → (pauseRun) → paused → (resumeRun) → running → (endRun) → finished
```

---

### 3.2 LocationTracker（GPS定位跟踪）

**职责**：管理GPS定位、距离计算、轨迹记录

**采样机制**：
1. **距离采样**：每移动5米触发一次位置更新
2. **时间采样**：按固定时间间隔（可配置：1/5/10/20/30/60秒）记录坐标点

**GPS数据过滤条件**：
- `horizontalAccuracy > 0 && < 20米` - 精度要求
- `locationAge < 5秒` - 数据时效性
- `distanceIncrement > 0 && < 200米` - 距离增量限制
- `speed < 10米/秒` - 速度限制（约36公里/小时）
- `timeInterval < 30秒` - 时间间隔限制

**GPS信号弱检测**：
- 阈值：`horizontalAccuracy > 15米`
- 触发条件：连续3次检测到弱信号
- 提示间隔：30秒内最多提示一次
- 播报条件：仅在跑步状态且距离>0时提示

**主要方法**：
- `startTracking()` - 开始GPS追踪
- `stopTracking()` - 停止GPS追踪
- `setSamplingInterval(_:)` - 设置时间采样间隔
- `reset()` - 重置追踪数据

---

### 3.3 CadenceTracker（步频追踪）

**职责**：使用陀螺仪（加速度计）检测步频

**检测原理**：
- 使用 `CMMotionManager` 获取加速度数据
- 检测加速度变化超过阈值（0.3）作为步伐
- 最小步间隔：0.3秒（防止重复计数）
- 计算窗口：10秒滑动窗口
- 平滑处理：70%旧值 + 30%新值

**主要方法**：
- `startTracking()` - 开始步频追踪
- `stopTracking()` - 停止步频追踪
- `reset()` - 重置步频数据

**平均步频计算**：
- 在跑步过程中累积所有步频值
- 平均值 = 总步频值 / 更新次数
- 仅在跑步状态下累积

---

### 3.4 VoiceAnnouncementManager（语音播报管理）

**职责**：管理所有语音播报功能

**播报类型**：

1. **时间间隔播报**
   - 触发条件：`elapsedTime - lastAnnouncedTime >= timeInterval`
   - 最小阈值：至少跑10秒后才播报
   - 播报内容："已经跑了X小时X分钟" 或 "已经跑了X分钟"
   - 仅在跑步状态下播报

2. **距离间隔播报**
   - 触发条件：`distance - lastAnnouncedDistance >= distanceInterval`
   - 最小阈值：至少跑0.01公里（10米）后才播报
   - 播报内容："已经跑了X公里，耗时X小时X分钟"
   - 仅在跑步状态下播报

3. **GPS信号弱提示**
   - 触发条件：连续3次检测到弱信号，且距离上次提示超过30秒
   - 播报内容："GPS信号弱，定位可能不准确"
   - 仅在跑步状态且距离>0时播报

4. **倒计时播报**
   - 触发条件：倒计时开始（3、2、1、开始）
   - 仅在开启语音播报时播报

**音频配置**：
- 语言：中文（zh-CN）
- 语速：0.5
- 音量：1.0
- 音调：1.0
- 音频会话：允许与音乐混合播放

**中断处理**：
- 支持音频中断恢复
- 中断后自动重新播报被中断的内容

---

### 3.5 CountdownManager（倒计时管理）

**职责**：管理跑步开始前的倒计时

**倒计时流程**：
1. 显示并播报"3"（如果开启语音）
2. 1秒后显示并播报"2"
3. 1秒后显示并播报"1"
4. 1秒后显示并播报"开始"，同时震动
5. 倒计时完成，开始实际跑步

**触发条件**：
- 用户点击"开始跑步"
- 设置中 `enableCountdown = true`

**主要方法**：
- `startCountdown()` - 开始倒计时
- `cancel()` - 取消倒计时

---

### 3.6 HapticFeedbackManager（震动反馈）

**职责**：管理震动反馈

**震动触发时机**：
- 倒计时到0时
- 时间间隔播报时（如果关闭语音）
- 距离间隔播报时（如果关闭语音）
- 震动强度：`.heavy`

---

### 3.7 RunRecordStore（记录存储管理）

**职责**：管理跑步记录的保存、加载、统计

**保存验证**：
- 最小距离：0.01公里（10米）
- 最小时长：5秒
- 不满足条件时提示用户，可选择强制保存

---

### 3.8 RunStatePersistence（跑步状态持久化管理）

**职责**：防止数据丢失，实现自动保存和恢复机制

**自动保存机制**：
- **保存间隔**：每30秒自动保存一次
- **保存时机**：
  - 定期保存（每30秒）
  - 应用进入后台时
  - 应用即将终止时（紧急保存）
- **保存内容**：
  - 开始时间
  - 累积暂停时间
  - 当前距离
  - GPS轨迹点
  - 步频累积数据
  - 跑步状态（running/paused）

**恢复机制**：
- **检查时机**：应用启动时自动检查
- **数据有效期**：24小时内有效，超过24小时自动清除
- **恢复选项**：用户可选择恢复或放弃未完成的跑步

**数据存储**：
- 使用 `UserDefaults` 存储
- JSON 编码格式
- 自动清理过期数据

**统计功能**：

1. **总体统计**
   - `totalRuns: Int` - 总跑步次数
   - `totalDistance: Double` - 总距离（公里）
   - `totalDuration: TimeInterval` - 总时长（秒）
   - `averagePace: Double` - 平均配速（分钟/公里）
   - `averageCadence: Int` - 平均步频（步/分钟）

2. **本周统计**
   - `thisWeekRuns: Int` - 本周跑步次数
   - `thisWeekDistance: Double` - 本周总距离（公里）
   - `thisWeekDuration: TimeInterval` - 本周总时长（秒）
   - `thisWeekAveragePace: Double` - 本周平均配速
   - `thisWeekAverageCadence: Int` - 本周平均步频

**记录排序**：按日期降序排列（最新的在前）

---

## 4. 用户界面

### 4.1 ContentView（主界面）

**显示内容**：
- "开始跑步"按钮
- "最近一次跑步"卡片（仅在未开始/已完成状态显示）
  - 日期、距离、时间、配速、步频
  - 点击可查看详情
- "本周统计"卡片（仅在未开始/已完成状态显示）
  - 跑步次数、总距离、总时长、平均配速
- "跑步记录"按钮
- "设置"按钮

**状态显示**：
- 显示当前跑步状态（如果正在跑步/暂停/倒计时）

---

### 4.2 RunningView（跑步界面）

**显示内容**：
- 耗时（大字体）
- 距离（大字体）
- 配速（格式：5'30" /km）
- 步频（步/分钟）
- 暂停/继续按钮
- 结束按钮

**状态处理**：
- 倒计时状态：显示倒计时数字
- 跑步状态：显示实时数据
- 暂停状态：显示暂停时的数据

**结束流程**：
1. 点击"结束"按钮
2. 自动暂停跑步
3. 显示确认对话框
4. 确认后验证记录（距离≥0.01公里，时长≥5秒）
5. 不满足条件时提示，可选择强制保存
6. 保存成功后返回主界面

---

### 4.3 RunHistoryView（记录列表）

**显示内容**：
- 总体统计卡片
  - 总次数、总距离、总时长、平均配速
- 跑步记录列表
  - 每条记录显示：日期、距离、时间、配速、步频、跑步次数

**交互**：
- 点击记录项查看详情

---

### 4.4 RunDetailView（记录详情）

**显示内容**：
- 日期和时间
- 距离（大字体）
- 平均配速（格式：5'30" /km）
- 平均步频（步/分钟）
- 平均速度（公里/小时）
- 地图轨迹（使用MapKit显示）

**地图优化**：
- 使用Douglas-Peucker算法简化GPS轨迹点
- 提高渲染性能

---

### 4.5 SettingsView（设置界面）

**设置项**：

1. **基本设置**
   - 开启语音播报（开关）
   - 跑步开始倒计时（开关）

2. **语音播报设置**
   - 时间间隔：每分钟、每10分钟、每30分钟、每小时
   - 距离间隔：每0.1公里、每0.5公里、每公里

3. **GPS设置**
   - GPS采样间隔：1秒、5秒、10秒、20秒、30秒、1分钟

**保存机制**：
- 修改后立即保存
- 设置立即生效（包括正在进行的跑步）

---

## 5. 关键逻辑流程

### 5.1 开始跑步流程

```
用户点击"开始跑步"
    ↓
检查设置 enableCountdown
    ↓
[是] → 进入 countdown 状态 → CountdownManager.startCountdown()
    ↓
倒计时：3 → 2 → 1 → 开始（震动）
    ↓
[否] → 直接进入 running 状态
    ↓
startActualRun():
    - 设置开始时间
    - 重置所有数据
    - 设置GPS采样间隔
    - 开始GPS追踪
    - 开始步频追踪
    - 启动计时器（0.1秒间隔）
```

### 5.2 暂停/恢复流程

**暂停**：
```
用户点击"暂停"
    ↓
state = .paused
    ↓
停止计时器
停止GPS追踪
停止步频追踪
记录暂停开始时间
```

**恢复**：
```
用户点击"继续"
    ↓
state = .running
    ↓
计算暂停时长，累加到 pausedTime
重置语音播报基准点
恢复GPS追踪
恢复步频追踪
重新启动计时器
```

### 5.3 结束跑步流程

```
用户点击"结束"
    ↓
自动暂停跑步（如果正在运行）
    ↓
显示确认对话框
    ↓
[取消] → 如果之前是running状态，恢复跑步
[确认] → 创建 RunRecord
    ↓
验证记录：
    - 距离 ≥ 0.01公里？
    - 时长 ≥ 5秒？
    ↓
[不满足] → 显示提示，可选择"强制保存"
[满足] → 直接保存
    ↓
保存到 RunRecordStore
    ↓
清除未完成的跑步状态
    ↓
state = .finished
    ↓
返回主界面
```

### 5.3.1 自动保存流程

```
跑步开始（startActualRun）
    ↓
启动自动保存定时器（每30秒）
    ↓
定时器触发 → 保存当前状态到本地
    ↓
应用进入后台 → 立即保存
    ↓
应用即将终止 → 紧急保存
    ↓
跑步结束 → 停止自动保存 → 清除保存的状态
```

### 5.3.2 恢复流程

```
应用启动
    ↓
检查是否存在未完成的跑步状态
    ↓
[存在] → 显示恢复提示对话框
    ↓
[取消] → 清除未完成的跑步状态
[恢复] → 恢复跑步状态：
    - 恢复开始时间、距离、轨迹点
    - 恢复步频累积数据
    - 计算暂停时长（如果之前是暂停状态）
    - 恢复GPS和步频追踪（如果之前是跑步状态）
    - 重新启动计时器和自动保存
    ↓
进入跑步界面，继续之前的跑步
```

### 5.4 语音播报流程

```
updateMetrics() 每0.1秒调用
    ↓
检查 state == .running
    ↓
[是] → VoiceAnnouncementManager.checkAndAnnounce()
    ↓
检查时间播报：
    - elapsedTime ≥ 10秒？
    - elapsedTime - lastAnnouncedTime ≥ timeInterval？
    ↓
[是] → 播报时间（如果开启语音）或震动
    ↓
检查距离播报：
    - distance ≥ 0.01公里？
    - distance - lastAnnouncedDistance ≥ distanceInterval？
    ↓
[是] → 播报距离（如果开启语音）或震动
```

### 5.5 GPS数据采集流程

```
LocationManager 位置更新
    ↓
检查GPS信号强度（checkGPSSignalStrength）
    ↓
[信号弱] → 连续3次？且距离上次提示>30秒？
    ↓
[是] → 通知 RunManager → 语音提示（如果开启）
    ↓
过滤GPS数据：
    - horizontalAccuracy > 0 && < 20米？
    - locationAge < 5秒？
    ↓
[通过] → 计算距离增量
    ↓
验证距离增量：
    - distanceIncrement > 0 && < 200米？
    - speed < 10米/秒？
    - timeInterval < 30秒？
    ↓
[通过] → 更新距离和坐标
    ↓
时间采样定时器触发（按配置间隔）
    ↓
获取当前位置 → 记录坐标点（即使距离未变化）
```

### 5.6 步频检测流程

```
CMMotionManager 加速度更新（0.1秒间隔）
    ↓
计算总加速度（忽略重力）
    ↓
加速度 > 阈值（0.3）？
    ↓
[是] → 距离上次步伐 ≥ 0.3秒？
    ↓
[是] → 步数+1
    ↓
定时器每秒更新步频：
    - 计算10秒窗口内的步数
    - 步频 = (步数 / 10秒) * 60
    - 平滑处理：70%旧值 + 30%新值
    ↓
通知 RunManager 更新步频
    ↓
累积步频值（用于计算平均值）
```

---

## 6. 数据格式与单位

### 6.1 时间格式
- 显示格式：`HH:MM:SS` 或 `MM:SS`（根据是否有小时）
- 存储单位：秒（TimeInterval）

### 6.2 距离格式
- 显示格式：`X.X 公里`（保留1位小数）
- 存储单位：公里
- 内部计算：米 → 公里转换

### 6.3 配速格式
- 显示格式：`5'30" /km`（分钟'秒" /km）
- 存储单位：分钟/公里
- 计算公式：`pace = (elapsedTime / 60.0) / distance`

### 6.4 步频格式
- 显示格式：`XXX 步/分钟`
- 存储单位：步/分钟

---

## 7. 权限与系统要求

### 7.1 所需权限
- **位置权限**：`NSLocationWhenInUseUsageDescription`
  - 用于GPS定位和轨迹记录
  - 请求时机：开始跑步时

### 7.2 系统要求
- iOS 14.0+
- 支持CoreLocation的设备
- 支持CoreMotion的设备（步频检测）

### 7.3 后台运行
- GPS追踪：不支持后台（`allowsBackgroundLocationUpdates = false`）
- 应用进入后台时：暂停GPS追踪，保持计时器运行

---

## 8. 性能优化

### 8.1 启动优化
- 语音合成器延迟初始化（lazy var）
- 音频会话延迟配置（0.5秒后）
- 位置服务延迟初始化（需要时才设置delegate）

### 8.2 地图优化
- GPS轨迹点简化（Douglas-Peucker算法）
- 减少渲染点数量，提高性能

### 8.3 定时器优化
- 所有Timer添加到`.common` RunLoop模式
- 确保在滚动等情况下也能正常工作

---

## 9. 错误处理

### 9.1 GPS权限处理
- 权限被拒绝：显示提示，无法使用GPS功能
- 位置服务未开启：显示提示，引导用户开启

### 9.2 GPS信号弱处理
- 连续3次检测到弱信号才提示
- 30秒内最多提示一次
- 仅在跑步状态且距离>0时提示

### 9.3 记录保存验证
- 距离不足：提示"距离过短（X公里，需要至少0.01公里）"
- 时长不足：提示"时间过短（X秒，需要至少5秒）"
- 提供"强制保存"选项

---

## 10. 配置默认值

### 10.1 RunSettings 默认值
- `timeInterval: 30` 分钟
- `distanceInterval: 1.0` 公里
- `enableVoiceAnnouncement: true`
- `enableCountdown: true`
- `gpsSamplingInterval: 5` 秒

### 10.2 GPS过滤阈值
- `horizontalAccuracy: < 20米`
- `locationAge: < 5秒`
- `distanceIncrement: 0-200米`
- `speed: < 10米/秒`
- `timeInterval: < 30秒`

### 10.3 步频检测参数
- `stepDetectionThreshold: 0.3`
- `minStepInterval: 0.3秒`
- `cadenceWindow: 10秒`
- 平滑系数：70%旧值 + 30%新值

---

## 11. 文件结构

```
DayDayRun/
├── Models/
│   ├── RunRecord.swift
│   ├── RunState.swift
│   ├── LocationCoordinate.swift
│   └── Settings.swift
├── Views/
│   ├── ContentView.swift
│   ├── RunningView.swift
│   ├── RunHistoryView.swift
│   ├── RunDetailView.swift
│   ├── RunRecordRow.swift
│   ├── RunMapView.swift
│   └── SettingsView.swift
├── Managers/
│   ├── RunManager.swift
│   ├── LocationTracker.swift
│   ├── CadenceTracker.swift
│   ├── VoiceAnnouncementManager.swift
│   ├── HapticFeedbackManager.swift
│   ├── CountdownManager.swift
│   └── RunRecordStore.swift
└── Utils/
    ├── RunMetricsFormatter.swift
    └── MapSimplifier.swift
```

---

## 12. 技术栈

- **UI框架**：SwiftUI
- **定位服务**：CoreLocation
- **运动检测**：CoreMotion
- **语音合成**：AVSpeechSynthesizer
- **地图显示**：MapKit
- **数据存储**：UserDefaults
- **状态管理**：ObservableObject / @Published

---

## 13. 注意事项

1. **GPS精度**：在室内或信号弱的地方，GPS数据可能不准确
2. **电量消耗**：GPS和陀螺仪持续运行会消耗电量
3. **数据验证**：所有GPS数据都经过严格过滤，确保准确性
4. **语音播报**：需要设备支持中文语音合成
5. **后台限制**：应用进入后台时GPS追踪会暂停

---

**文档版本**：1.0  
**最后更新**：2025年（功能完成时）  
**维护说明**：本文档为静态文档，除非用户明确要求，否则不会同步更新代码变更。

