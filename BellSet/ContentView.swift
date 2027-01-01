import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            UpNextView()
                .tabItem { Label("接下来", systemImage: "bell.badge") }
            SetsView()
                .tabItem { Label("闹钟组", systemImage: "list.bullet.rectangle") }
            QuickView()
                .tabItem { Label("快速闹钟", systemImage: "bolt") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .tint(.indigo)
    }
}

// MARK: - 接下来

struct UpNextView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var updateChecker: UpdateChecker
    @State private var now = Date()
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    headerCard
                    if let update = updateChecker.updateAvailable {
                        updateBanner(version: update.version, url: update.downloadURL)
                    }
                    if !store.permissionGranted {
                        permissionCard
                    }
                    todayList
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("铃组定时")
            .onReceive(timer) { tick in
                now = tick
                // 有闹钟刚响过时滚动补排后续通知
                if Int(tick.timeIntervalSince1970) % 30 == 0 {
                    store.cleanupPastQuickAlarms()
                }
            }
        }
    }

    private var occurrences: [Occurrence] {
        store.upcomingOccurrences(days: 2, limit: 50).filter { $0.date > now.addingTimeInterval(-5) }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("下一个闹钟")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
            if let next = occurrences.first {
                Text(countdownText(to: next.date))
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                Text("\(timeText(next.date)) · \(next.setName) · \(next.title)")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.95))
            } else {
                Text("暂无")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text("去「闹钟组」打开一组，或设一个快速闹钟")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            LinearGradient(colors: [.indigo, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func updateBanner(version: String, url: URL) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.circle.fill")
                .foregroundStyle(.green)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text("有新版本").font(.headline)
                Text(version).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Link("下载", destination: url)
                .buttonStyle(.borderedProminent)
                .tint(.green)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var permissionCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "bell.slash")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("通知未开启").font(.headline)
                Text("不开通知，闹钟到点不会响。").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button("开启") { store.requestPermission() }
                .buttonStyle(.borderedProminent)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var todayList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("接下来 48 小时")
                .font(.headline)
            if occurrences.isEmpty {
                Text("没有已开启的闹钟。")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                ForEach(occurrences.prefix(20)) { occ in
                    HStack(spacing: 12) {
                        VStack(spacing: 0) {
                            Text(timeText(occ.date))
                                .font(.headline)
                                .monospacedDigit()
                            Text(dayText(occ.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(width: 64)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(occ.title).font(.body)
                            Text(occ.setName).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(relativeText(to: occ.date))
                            .font(.caption)
                            .foregroundStyle(.indigo)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
        }
    }

    private func countdownText(to date: Date) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(now)))
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }

    private func relativeText(to date: Date) -> String {
        let minutes = Int(date.timeIntervalSince(now) / 60)
        if minutes < 1 { return "马上" }
        if minutes < 60 { return "\(minutes) 分钟后" }
        let h = minutes / 60
        let m = minutes % 60
        return m == 0 ? "\(h) 小时后" : "\(h) 小时 \(m) 分后"
    }

    private func timeText(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    private func dayText(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "今天" }
        if cal.isDateInTomorrow(date) { return "明天" }
        let f = DateFormatter()
        f.dateFormat = "M月d日"
        return f.string(from: date)
    }
}

// MARK: - 闹钟组列表

struct SetsView: View {
    @EnvironmentObject var store: Store
    @State private var editingSet: AlarmSet?
    @State private var creatingNew = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.sets) { set in
                    HStack(spacing: 12) {
                        Image(systemName: set.kind.icon)
                            .font(.title3)
                            .foregroundStyle(set.isOn ? .indigo : .secondary)
                            .frame(width: 36, height: 36)
                            .background(Color.indigo.opacity(set.isOn ? 0.12 : 0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(set.name)
                                .font(.headline)
                                .foregroundStyle(set.isOn ? .primary : .secondary)
                            Text(set.summary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { set.isOn },
                            set: { store.toggleSet(set, on: $0) }
                        ))
                        .labelsHidden()
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { editingSet = set }
                }
                .onDelete { store.deleteSets(at: $0) }

                Section {
                    Button {
                        creatingNew = true
                    } label: {
                        Label("新建闹钟组", systemImage: "plus.circle.fill")
                    }
                    Menu {
                        Button("早间日程模板") { addTemplate(index: 0) }
                        Button("整点报时模板") { addTemplate(index: 1) }
                        Button("番茄钟模板") { addTemplate(index: 2) }
                        Button("半小时提醒模板") { addTemplate(index: 3) }
                        Button("喝水提醒（每小时）") { addWaterTemplate() }
                    } label: {
                        Label("从模板添加", systemImage: "doc.on.doc")
                    }
                }
            }
            .navigationTitle("闹钟组")
            .sheet(item: $editingSet) { set in
                SetEditorView(set: set) { store.upsert($0) }
            }
            .sheet(isPresented: $creatingNew) {
                SetEditorView(set: AlarmSet()) { store.upsert($0) }
            }
        }
    }

    private func addTemplate(index: Int) {
        var template = Store.templates()[index]
        template.id = UUID()
        store.upsert(template)
    }

    private func addWaterTemplate() {
        var set = AlarmSet(name: "喝水提醒", kind: .hourly)
        set.hourlyMinute = 0
        set.startHour = 9
        set.endHour = 21
        set.hourlyTitle = "喝口水，活动一下"
        set.weekdays = [1, 2, 3, 4, 5, 6, 7]
        store.upsert(set)
    }
}
