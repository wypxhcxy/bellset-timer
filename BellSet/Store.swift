import Foundation
import UserNotifications

@MainActor
final class Store: ObservableObject {
    @Published var sets: [AlarmSet] = []
    @Published var quickAlarms: [QuickAlarm] = []
    @Published var permissionGranted: Bool = false

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("bellset-data.json")
    }

    private struct Payload: Codable {
        var sets: [AlarmSet]
        var quickAlarms: [QuickAlarm]
    }

    init() {
        load()
        cleanupPastQuickAlarms()
        Task { await refreshPermission() }
    }

    // MARK: - Persistence

    private func load() {
        if let data = try? Data(contentsOf: fileURL),
           let payload = try? JSONDecoder().decode(Payload.self, from: data) {
            sets = payload.sets
            quickAlarms = payload.quickAlarms
        } else {
            sets = Self.templates()
        }
    }

    func save() {
        let payload = Payload(sets: sets, quickAlarms: quickAlarms)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: fileURL, options: .atomic)
        }
        rescheduleNotifications()
    }

    static func templates() -> [AlarmSet] {
        var morning = AlarmSet(name: "早间日程", kind: .specific)
        morning.items = [
            AlarmItem(hour: 7, minute: 0, title: "起床"),
            AlarmItem(hour: 7, minute: 30, title: "吃早餐"),
            AlarmItem(hour: 8, minute: 0, title: "整理背包，准备出门")
        ]

        var hourly = AlarmSet(name: "整点报时", kind: .hourly)
        hourly.hourlyMinute = 50
        hourly.startHour = 9
        hourly.endHour = 17
        hourly.hourlyTitle = "起来伸个懒腰"
        hourly.announceTime = true

        var pomodoro = AlarmSet(name: "番茄钟", kind: .sequence)
        pomodoro.steps = [
            SequenceStep(minutes: 25, title: "专注结束，休息一下"),
            SequenceStep(minutes: 5, title: "休息结束，继续专注")
        ]
        pomodoro.repeatSequence = true

        var halfHour = AlarmSet(name: "半小时提醒", kind: .interval)
        halfHour.intervalStartHour = 9
        halfHour.intervalStartMinute = 0
        halfHour.intervalEndHour = 17
        halfHour.intervalEndMinute = 0
        halfHour.everyMinutes = 30
        halfHour.intervalTitle = "半小时到了，活动一下"

        return [morning, hourly, pomodoro, halfHour]
    }

    // MARK: - Mutations

    func toggleSet(_ set: AlarmSet, on: Bool) {
        guard let idx = sets.firstIndex(where: { $0.id == set.id }) else { return }
        sets[idx].isOn = on
        if sets[idx].kind == .sequence {
            sets[idx].sequenceStart = on ? Date() : nil
        }
        save()
    }

    func upsert(_ set: AlarmSet) {
        if let idx = sets.firstIndex(where: { $0.id == set.id }) {
            var updated = set
            // 序列组在编辑后若处于开启状态，从现在重新计时
            if updated.kind == .sequence && updated.isOn && sets[idx].steps != updated.steps {
                updated.sequenceStart = Date()
            }
            sets[idx] = updated
        } else {
            var newSet = set
            if newSet.kind == .sequence && newSet.isOn && newSet.sequenceStart == nil {
                newSet.sequenceStart = Date()
            }
            sets.append(newSet)
        }
        save()
    }

    func deleteSets(at offsets: IndexSet) {
        sets.remove(atOffsets: offsets)
        save()
    }

    func addQuickAlarm(afterMinutes minutes: Int, title: String, soundID: String, speak: Bool) {
        let alarm = QuickAlarm(
            fireDate: Date().addingTimeInterval(TimeInterval(minutes * 60)),
            title: title.isEmpty ? "快速闹钟" : title,
            soundID: soundID,
            speakTitle: speak
        )
        quickAlarms.append(alarm)
        quickAlarms.sort { $0.fireDate < $1.fireDate }
        save()
    }

    func addQuickAlarm(at date: Date, title: String, soundID: String, speak: Bool) {
        var fire = date
        if fire <= Date() { fire = Calendar.current.date(byAdding: .day, value: 1, to: fire) ?? fire }
        let alarm = QuickAlarm(
            fireDate: fire,
            title: title.isEmpty ? "快速闹钟" : title,
            soundID: soundID,
            speakTitle: speak
        )
        quickAlarms.append(alarm)
        quickAlarms.sort { $0.fireDate < $1.fireDate }
        save()
    }

    func cancelQuickAlarm(_ alarm: QuickAlarm) {
        quickAlarms.removeAll { $0.id == alarm.id }
        save()
    }

    func cleanupPastQuickAlarms() {
        let before = quickAlarms.count
        quickAlarms.removeAll { $0.fireDate < Date().addingTimeInterval(-60) }
        if quickAlarms.count != before { save() }
    }

    // MARK: - Occurrences

    /// 计算未来若干天内所有开启的闹钟组 + 快速闹钟的触发时刻
    func upcomingOccurrences(days: Int = 14, limit: Int = 200) -> [Occurrence] {
        let now = Date()
        let cal = Calendar.current
        var result: [Occurrence] = []

        for alarm in quickAlarms where alarm.fireDate > now {
            result.append(Occurrence(
                date: alarm.fireDate, setName: "快速闹钟", title: alarm.title,
                soundID: alarm.soundID, speakTitle: alarm.speakTitle,
                announceTime: false, sourceID: "quick-\(alarm.id.uuidString)"))
        }

        for set in sets where set.isOn {
            switch set.kind {
            case .specific:
                for dayOffset in 0..<days {
                    guard let day = cal.date(byAdding: .day, value: dayOffset, to: cal.startOfDay(for: now)) else { continue }
                    let weekday = cal.component(.weekday, from: day)
                    guard set.weekdays.contains(weekday) else { continue }
                    for item in set.items {
                        var comps = cal.dateComponents([.year, .month, .day], from: day)
                        comps.hour = item.hour
                        comps.minute = item.minute
                        comps.second = 0
                        if let date = cal.date(from: comps), date > now {
                            result.append(Occurrence(
                                date: date, setName: set.name, title: item.title,
                                soundID: set.soundID, speakTitle: set.speakTitle,
                                announceTime: set.announceTime, sourceID: "set-\(set.id.uuidString)"))
                        }
                    }
                }
            case .hourly:
                let lo = min(set.startHour, set.endHour)
                let hi = max(set.startHour, set.endHour)
                for dayOffset in 0..<min(days, 7) {
                    guard let day = cal.date(byAdding: .day, value: dayOffset, to: cal.startOfDay(for: now)) else { continue }
                    let weekday = cal.component(.weekday, from: day)
                    guard set.weekdays.contains(weekday) else { continue }
                    for hour in lo...hi {
                        var comps = cal.dateComponents([.year, .month, .day], from: day)
                        comps.hour = hour
                        comps.minute = set.hourlyMinute
                        comps.second = 0
                        if let date = cal.date(from: comps), date > now {
                            result.append(Occurrence(
                                date: date, setName: set.name, title: set.hourlyTitle,
                                soundID: set.soundID, speakTitle: set.speakTitle,
                                announceTime: set.announceTime, sourceID: "set-\(set.id.uuidString)"))
                        }
                    }
                }
            case .interval:
                let every = max(1, set.everyMinutes)
                let startMinutes = set.intervalStartHour * 60 + set.intervalStartMinute
                let endMinutes = set.intervalEndHour * 60 + set.intervalEndMinute
                if endMinutes >= startMinutes {
                    for dayOffset in 0..<min(days, 7) {
                        guard let day = cal.date(byAdding: .day, value: dayOffset, to: cal.startOfDay(for: now)) else { continue }
                        let weekday = cal.component(.weekday, from: day)
                        guard set.weekdays.contains(weekday) else { continue }
                        var minuteOfDay = startMinutes
                        while minuteOfDay <= endMinutes {
                            var comps = cal.dateComponents([.year, .month, .day], from: day)
                            comps.hour = minuteOfDay / 60
                            comps.minute = minuteOfDay % 60
                            comps.second = 0
                            if let date = cal.date(from: comps), date > now {
                                result.append(Occurrence(
                                    date: date, setName: set.name, title: set.intervalTitle,
                                    soundID: set.soundID, speakTitle: set.speakTitle,
                                    announceTime: set.announceTime, sourceID: "set-\(set.id.uuidString)"))
                            }
                            minuteOfDay += every
                        }
                    }
                }
            case .sequence:
                guard let start = set.sequenceStart, !set.steps.isEmpty else { continue }
                let cycleMinutes = set.steps.reduce(0) { $0 + max(1, $1.minutes) }
                guard cycleMinutes > 0 else { continue }
                var cycleStart = start
                // 跳过已经过去的完整周期
                if set.repeatSequence {
                    let elapsed = now.timeIntervalSince(start)
                    if elapsed > 0 {
                        let cyclesPassed = Int(elapsed / TimeInterval(cycleMinutes * 60))
                        cycleStart = start.addingTimeInterval(TimeInterval(cyclesPassed * cycleMinutes * 60))
                    }
                }
                var produced = 0
                var guardCount = 0
                while produced < 40 && guardCount < 200 {
                    guardCount += 1
                    var cursor = cycleStart
                    for step in set.steps {
                        cursor = cursor.addingTimeInterval(TimeInterval(max(1, step.minutes) * 60))
                        if cursor > now {
                            result.append(Occurrence(
                                date: cursor, setName: set.name, title: step.title,
                                soundID: set.soundID, speakTitle: set.speakTitle,
                                announceTime: set.announceTime, sourceID: "set-\(set.id.uuidString)"))
                            produced += 1
                        }
                    }
                    if !set.repeatSequence { break }
                    cycleStart = cycleStart.addingTimeInterval(TimeInterval(cycleMinutes * 60))
                    if cycleStart > now.addingTimeInterval(TimeInterval(days * 86400)) { break }
                }
            }
        }

        return Array(result.sorted { $0.date < $1.date }.prefix(limit))
    }

    // MARK: - Notifications

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            Task { @MainActor in
                self.permissionGranted = granted
                if granted { self.rescheduleNotifications() }
            }
        }
    }

    func refreshPermission() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permissionGranted = settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional
    }

    /// iOS 待发通知上限 64 条：只排最近的 60 条，App 打开时滚动补排
    func rescheduleNotifications() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map { $0.identifier }.filter { $0.hasPrefix("bellset-") }
            center.removePendingNotificationRequests(withIdentifiers: ids)

            let occurrences = self.upcomingOccurrences(limit: 60)
            for occ in occurrences {
                let content = UNMutableNotificationContent()
                content.title = occ.setName
                var body = occ.title
                if occ.announceTime {
                    let f = DateFormatter()
                    f.dateFormat = "HH:mm"
                    body = "现在是 \(f.string(from: occ.date))，\(occ.title)"
                }
                content.body = body
                if let file = SoundCatalog.option(occ.soundID).fileName {
                    content.sound = UNNotificationSound(named: UNNotificationSoundName(file))
                } else {
                    content.sound = .default
                }
                content.userInfo = [
                    "speech": occ.speakTitle ? body : "",
                    "announceTime": occ.announceTime
                ]
                let interval = max(1, occ.date.timeIntervalSinceNow)
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "bellset-\(occ.id)",
                    content: content,
                    trigger: trigger)
                center.add(request)
            }
        }
    }
}
