import SwiftUI

struct SetEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State var set: AlarmSet
    var onSave: (AlarmSet) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("基本") {
                    TextField("名称", text: $set.name)
                    Picker("类型", selection: $set.kind) {
                        ForEach(AlarmKind.allCases) { kind in
                            Label(kind.label, systemImage: kind.icon).tag(kind)
                        }
                    }
                    Toggle("开启这一组", isOn: $set.isOn)
                }

                if set.kind != .sequence {
                    Section("重复") {
                        WeekdayPicker(weekdays: $set.weekdays)
                    }
                }

                switch set.kind {
                case .specific:
                    specificSection
                case .hourly:
                    hourlySection
                case .interval:
                    intervalSection
                case .sequence:
                    sequenceSection
                }

                Section("声音与朗读") {
                    Picker("提示音", selection: $set.soundID) {
                        ForEach(SoundCatalog.all) { sound in
                            Text(sound.label).tag(sound.id)
                        }
                    }
                    Button {
                        SoundPlayer.shared.preview(soundID: set.soundID)
                    } label: {
                        Label("试听提示音", systemImage: "play.circle")
                    }
                    Toggle("朗读标题", isOn: $set.speakTitle)
                    Toggle("报时（朗读当前时间）", isOn: $set.announceTime)
                    Text("朗读在 App 打开或点开通知时播放；锁屏时以通知声音和横幅提醒。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(set.name.isEmpty ? "闹钟组" : set.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        var result = set
                        if result.name.trimmingCharacters(in: .whitespaces).isEmpty {
                            result.name = "闹钟组"
                        }
                        if result.kind == .sequence && result.isOn {
                            result.sequenceStart = Date()
                        }
                        onSave(result)
                        dismiss()
                    }
                }
            }
        }
    }

    // MARK: - 指定时间

    private var specificSection: some View {
        Section("时刻列表") {
            ForEach($set.items) { $item in
                VStack(alignment: .leading, spacing: 6) {
                    DatePicker("时间", selection: Binding(
                        get: {
                            var comps = DateComponents()
                            comps.hour = item.hour
                            comps.minute = item.minute
                            return Calendar.current.date(from: comps) ?? Date()
                        },
                        set: { date in
                            item.hour = Calendar.current.component(.hour, from: date)
                            item.minute = Calendar.current.component(.minute, from: date)
                        }
                    ), displayedComponents: .hourAndMinute)
                    TextField("标题", text: $item.title)
                }
            }
            .onDelete { set.items.remove(atOffsets: $0) }
            Button {
                set.items.append(AlarmItem(hour: 9, minute: 0, title: "提醒"))
            } label: {
                Label("添加时刻", systemImage: "plus")
            }
        }
    }

    // MARK: - 每小时

    private var hourlySection: some View {
        Section("每小时报时") {
            Stepper("每小时第 \(set.hourlyMinute) 分钟响", value: $set.hourlyMinute, in: 0...59)
            Stepper("开始时段 \(set.startHour) 点", value: $set.startHour, in: 0...23)
            Stepper("结束时段 \(set.endHour) 点", value: $set.endHour, in: 0...23)
            TextField("标题", text: $set.hourlyTitle)
            Text("例如开始 9 点、结束 17 点、第 50 分钟：9:50、10:50 … 17:50 各响一次。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 时段间隔

    private var intervalSection: some View {
        Section("时段间隔（时段内每隔一段时间响）") {
            DatePicker("开始时间", selection: timeBinding(hour: $set.intervalStartHour, minute: $set.intervalStartMinute),
                       displayedComponents: .hourAndMinute)
            DatePicker("结束时间", selection: timeBinding(hour: $set.intervalEndHour, minute: $set.intervalEndMinute),
                       displayedComponents: .hourAndMinute)
            HStack(spacing: 8) {
                ForEach([15, 30, 45, 60], id: \.self) { minutes in
                    Button("\(minutes) 分钟") { set.everyMinutes = minutes }
                        .buttonStyle(.bordered)
                        .tint(set.everyMinutes == minutes ? .indigo : .gray)
                }
            }
            Stepper("每隔 \(set.everyMinutes) 分钟响一次", value: $set.everyMinutes, in: 1...480, step: 5)
            TextField("标题", text: $set.intervalTitle)
            Text(intervalExample)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var intervalExample: String {
        let start = set.intervalStartHour * 60 + set.intervalStartMinute
        let end = set.intervalEndHour * 60 + set.intervalEndMinute
        guard end >= start, set.everyMinutes > 0 else {
            return "结束时间要晚于开始时间，否则不会响。"
        }
        let count = (end - start) / set.everyMinutes + 1
        let startText = String(format: "%02d:%02d", set.intervalStartHour, set.intervalStartMinute)
        let endText = String(format: "%02d:%02d", set.intervalEndHour, set.intervalEndMinute)
        return "例如 \(startText) 开始、\(endText) 结束、每 \(set.everyMinutes) 分钟：一天共响 \(count) 次，含开始和结束时刻。"
    }

    private func timeBinding(hour: Binding<Int>, minute: Binding<Int>) -> Binding<Date> {
        Binding(
            get: {
                var comps = DateComponents()
                comps.hour = hour.wrappedValue
                comps.minute = minute.wrappedValue
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { date in
                hour.wrappedValue = Calendar.current.component(.hour, from: date)
                minute.wrappedValue = Calendar.current.component(.minute, from: date)
            }
        )
    }

    // MARK: - 间隔序列

    private var sequenceSection: some View {
        Section("间隔序列（从开启时刻起算）") {
            ForEach($set.steps) { $step in
                VStack(alignment: .leading, spacing: 6) {
                    Stepper("\(step.minutes) 分钟后响", value: $step.minutes, in: 1...480)
                    TextField("标题", text: $step.title)
                }
            }
            .onDelete { set.steps.remove(atOffsets: $0) }
            Button {
                set.steps.append(SequenceStep(minutes: 10, title: "提醒"))
            } label: {
                Label("添加一步", systemImage: "plus")
            }
            Toggle("循环重复整组", isOn: $set.repeatSequence)
            Text("番茄钟示例：25 分钟专注 → 5 分钟休息，循环。保存并开启后从现在开始计时。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct WeekdayPicker: View {
    @Binding var weekdays: [Int]
    private let order: [(value: Int, label: String)] = [
        (2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ForEach(order, id: \.value) { day in
                    let selected = weekdays.contains(day.value)
                    Button {
                        if selected {
                            weekdays.removeAll { $0 == day.value }
                        } else {
                            weekdays.append(day.value)
                        }
                    } label: {
                        Text(day.label)
                            .font(.subheadline.bold())
                            .frame(width: 38, height: 38)
                            .background(selected ? Color.indigo : Color(.tertiarySystemFill))
                            .foregroundStyle(selected ? .white : .primary)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack(spacing: 12) {
                Button("每天") { weekdays = [1, 2, 3, 4, 5, 6, 7] }
                Button("工作日") { weekdays = [2, 3, 4, 5, 6] }
                Button("周末") { weekdays = [1, 7] }
            }
            .font(.subheadline)
            if weekdays.isEmpty {
                Text("至少选一天，否则不会响。")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
    }
}
