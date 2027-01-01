import Foundation

enum AlarmKind: String, Codable, CaseIterable, Identifiable {
    case specific   // 指定时间：一组固定时刻
    case hourly     // 每小时：时段内每小时第 X 分钟
    case sequence   // 从现在开始：间隔序列（番茄钟等）

    var id: String { rawValue }
    var label: String {
        switch self {
        case .specific: return "指定时间"
        case .hourly: return "每小时报时"
        case .sequence: return "间隔序列"
        }
    }
    var icon: String {
        switch self {
        case .specific: return "clock"
        case .hourly: return "bell"
        case .sequence: return "timer"
        }
    }
}

struct AlarmItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var hour: Int = 8
    var minute: Int = 0
    var title: String = "提醒"

    var timeText: String { String(format: "%02d:%02d", hour, minute) }
}

struct SequenceStep: Identifiable, Codable, Equatable {
    var id = UUID()
    var minutes: Int = 25
    var title: String = "专注结束"
}

struct AlarmSet: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String = "新闹钟组"
    var kind: AlarmKind = .specific
    var isOn: Bool = false
    /// Calendar weekday: 1=周日 ... 7=周六
    var weekdays: [Int] = [2, 3, 4, 5, 6]
    var items: [AlarmItem] = [AlarmItem(hour: 8, minute: 0, title: "起床")]
    var hourlyMinute: Int = 50
    var startHour: Int = 9
    var endHour: Int = 17
    var hourlyTitle: String = "起来伸个懒腰"
    var steps: [SequenceStep] = [
        SequenceStep(minutes: 25, title: "专注结束，休息一下"),
        SequenceStep(minutes: 5, title: "休息结束，继续专注")
    ]
    var repeatSequence: Bool = true
    var sequenceStart: Date? = nil
    var soundID: String = "chime"
    var speakTitle: Bool = true
    var announceTime: Bool = false

    var summary: String {
        switch kind {
        case .specific:
            let times = items.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
                .map { $0.timeText }.joined(separator: "、")
            return "\(weekdayText) · \(times.isEmpty ? "未设置时间" : times)"
        case .hourly:
            return "\(weekdayText) · \(startHour):\(String(format: "%02d", hourlyMinute))–\(endHour):\(String(format: "%02d", hourlyMinute)) 每小时"
        case .sequence:
            let seq = steps.map { "\($0.minutes)分" }.joined(separator: " → ")
            return seq + (repeatSequence ? " · 循环" : " · 一轮")
        }
    }

    var weekdayText: String {
        let set = Set(weekdays)
        if set == Set(1...7) { return "每天" }
        if set == Set([2, 3, 4, 5, 6]) { return "周一至周五" }
        if set == Set([1, 7]) { return "周末" }
        let names = [1: "日", 2: "一", 3: "二", 4: "三", 5: "四", 6: "五", 7: "六"]
        let order = [2, 3, 4, 5, 6, 7, 1]
        return order.filter { set.contains($0) }.map { "周" + (names[$0] ?? "") }.joined(separator: " ")
    }
}

struct QuickAlarm: Identifiable, Codable, Equatable {
    var id = UUID()
    var fireDate: Date
    var title: String
    var soundID: String = "chime"
    var speakTitle: Bool = true
}

struct Occurrence: Identifiable {
    var id: String { "\(sourceID)-\(Int(date.timeIntervalSince1970))" }
    var date: Date
    var setName: String
    var title: String
    var soundID: String
    var speakTitle: Bool
    var announceTime: Bool
    var sourceID: String
}

struct SoundOption: Identifiable {
    var id: String
    var label: String
    var fileName: String?   // nil = 系统默认提示音
}

enum SoundCatalog {
    static let all: [SoundOption] = [
        SoundOption(id: "chime", label: "清脆铃声", fileName: "chime.wav"),
        SoundOption(id: "ding", label: "叮咚", fileName: "ding.wav"),
        SoundOption(id: "soft", label: "柔和木琴", fileName: "soft.wav"),
        SoundOption(id: "urgent", label: "急促提醒", fileName: "urgent.wav"),
        SoundOption(id: "default", label: "系统默认", fileName: nil)
    ]
    static func option(_ id: String) -> SoundOption {
        all.first { $0.id == id } ?? all[0]
    }
}
