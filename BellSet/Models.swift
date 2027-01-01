import Foundation

enum AlarmKind: String, Codable, CaseIterable, Identifiable {
    case specific   // 指定时间：一组固定时刻
    case hourly     // 每小时：时段内每小时第 X 分钟
    case interval   // 时段间隔：某时段内每隔 X 分钟响一次
    case sequence   // 从现在开始：间隔序列（番茄钟等）

    var id: String { rawValue }
    var label: String {
        switch self {
        case .specific: return "指定时间"
        case .hourly: return "每小时报时"
        case .interval: return "时段间隔"
        case .sequence: return "间隔序列"
        }
    }
    var icon: String {
        switch self {
        case .specific: return "clock"
        case .hourly: return "bell"
        case .interval: return "repeat"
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
    var intervalStartHour: Int = 9
    var intervalStartMinute: Int = 0
    var intervalEndHour: Int = 17
    var intervalEndMinute: Int = 0
    var everyMinutes: Int = 30
    var intervalTitle: String = "半小时提醒"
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
        case .interval:
            let start = String(format: "%02d:%02d", intervalStartHour, intervalStartMinute)
            let end = String(format: "%02d:%02d", intervalEndHour, intervalEndMinute)
            return "\(weekdayText) · \(start)–\(end) 每 \(everyMinutes) 分钟"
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


extension AlarmSet {
    enum CodingKeys: String, CodingKey {
        case id, name, kind, isOn, weekdays, items
        case hourlyMinute, startHour, endHour, hourlyTitle
        case intervalStartHour, intervalStartMinute, intervalEndHour, intervalEndMinute
        case everyMinutes, intervalTitle
        case steps, repeatSequence, sequenceStart, soundID, speakTitle, announceTime
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "闹钟组"
        kind = try c.decodeIfPresent(AlarmKind.self, forKey: .kind) ?? .specific
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? false
        weekdays = try c.decodeIfPresent([Int].self, forKey: .weekdays) ?? [2, 3, 4, 5, 6]
        items = try c.decodeIfPresent([AlarmItem].self, forKey: .items) ?? []
        hourlyMinute = try c.decodeIfPresent(Int.self, forKey: .hourlyMinute) ?? 50
        startHour = try c.decodeIfPresent(Int.self, forKey: .startHour) ?? 9
        endHour = try c.decodeIfPresent(Int.self, forKey: .endHour) ?? 17
        hourlyTitle = try c.decodeIfPresent(String.self, forKey: .hourlyTitle) ?? "起来伸个懒腰"
        intervalStartHour = try c.decodeIfPresent(Int.self, forKey: .intervalStartHour) ?? 9
        intervalStartMinute = try c.decodeIfPresent(Int.self, forKey: .intervalStartMinute) ?? 0
        intervalEndHour = try c.decodeIfPresent(Int.self, forKey: .intervalEndHour) ?? 17
        intervalEndMinute = try c.decodeIfPresent(Int.self, forKey: .intervalEndMinute) ?? 0
        everyMinutes = try c.decodeIfPresent(Int.self, forKey: .everyMinutes) ?? 30
        intervalTitle = try c.decodeIfPresent(String.self, forKey: .intervalTitle) ?? "半小时提醒"
        steps = try c.decodeIfPresent([SequenceStep].self, forKey: .steps) ?? []
        repeatSequence = try c.decodeIfPresent(Bool.self, forKey: .repeatSequence) ?? true
        sequenceStart = try c.decodeIfPresent(Date.self, forKey: .sequenceStart)
        soundID = try c.decodeIfPresent(String.self, forKey: .soundID) ?? "chime"
        speakTitle = try c.decodeIfPresent(Bool.self, forKey: .speakTitle) ?? true
        announceTime = try c.decodeIfPresent(Bool.self, forKey: .announceTime) ?? false
    }
}
