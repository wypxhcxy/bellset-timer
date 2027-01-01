import SwiftUI

struct QuickView: View {
    @EnvironmentObject var store: Store
    @State private var title: String = ""
    @State private var customMinutes: Int = 10
    @State private var specificTime: Date = Date().addingTimeInterval(3600)
    @State private var soundID: String = "chime"
    @State private var speak: Bool = true
    @State private var justAdded: String?

    private let presets = [5, 10, 15, 25, 30, 60]
    private let commonTitles = ["休息一下", "喝水", "出门", "开会", "吃药", "专注结束"]

    var body: some View {
        NavigationStack {
            Form {
                Section("标题") {
                    TextField("例如：起来活动一下", text: $title)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(commonTitles, id: \.self) { name in
                                Button(name) { title = name }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                            }
                        }
                    }
                }

                Section("多少分钟后响") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(presets, id: \.self) { minutes in
                            Button {
                                add(minutes: minutes)
                            } label: {
                                Text("\(minutes) 分钟")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)
                        }
                    }
                    .padding(.vertical, 4)

                    Stepper("自定义 \(customMinutes) 分钟", value: $customMinutes, in: 1...1440)
                    Button {
                        add(minutes: customMinutes)
                    } label: {
                        Label("设定 \(customMinutes) 分钟后提醒", systemImage: "timer")
                    }
                }

                Section("在某个时刻响") {
                    DatePicker("时刻", selection: $specificTime, displayedComponents: .hourAndMinute)
                    Button {
                        store.addQuickAlarm(at: specificTime, title: title, soundID: soundID, speak: speak)
                        flash("已设定 \(timeText(specificTime)) 提醒（已过则明天）")
                    } label: {
                        Label("设定时刻提醒", systemImage: "clock")
                    }
                }

                Section("声音与朗读") {
                    Picker("提示音", selection: $soundID) {
                        ForEach(SoundCatalog.all) { sound in
                            Text(sound.label).tag(sound.id)
                        }
                    }
                    Toggle("朗读标题", isOn: $speak)
                }

                if let message = justAdded {
                    Section {
                        Label(message, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }

                Section("已设定的快速闹钟") {
                    if store.quickAlarms.isEmpty {
                        Text("暂无。快速闹钟响过后会自动消失。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.quickAlarms) { alarm in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(alarm.title).font(.headline)
                                    Text(dateText(alarm.fireDate))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    store.cancelQuickAlarm(alarm)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle("快速闹钟")
        }
    }

    private func add(minutes: Int) {
        store.addQuickAlarm(afterMinutes: minutes, title: title, soundID: soundID, speak: speak)
        let fire = Date().addingTimeInterval(TimeInterval(minutes * 60))
        flash("已设定 \(minutes) 分钟后（\(timeText(fire))）提醒")
    }

    private func flash(_ message: String) {
        justAdded = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            if justAdded == message { justAdded = nil }
        }
    }

    private func timeText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    private func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return f.string(from: date)
    }
}
