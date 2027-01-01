import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var updateChecker: UpdateChecker

    var body: some View {
        NavigationStack {
            Form {
                Section("通知权限") {
                    HStack {
                        Text("状态")
                        Spacer()
                        Text(store.permissionGranted ? "已开启" : "未开启")
                            .foregroundStyle(store.permissionGranted ? .green : .orange)
                    }
                    if !store.permissionGranted {
                        Button("请求开启通知") { store.requestPermission() }
                    }
                    Button("打开系统设置") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    Text("建议在系统设置里把本 App 的通知设为「横幅 + 声音」，并允许在锁定屏幕显示。静音模式下普通通知声音会被系统压低，这是 iOS 的限制。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("试听与测试") {
                    ForEach(SoundCatalog.all) { sound in
                        Button {
                            SoundPlayer.shared.preview(soundID: sound.id)
                        } label: {
                            HStack {
                                Text(sound.label)
                                Spacer()
                                Image(systemName: "play.circle")
                            }
                        }
                    }
                    Button {
                        SoundPlayer.shared.speak("现在是测试时间，起来伸个懒腰")
                    } label: {
                        Label("测试朗读", systemImage: "speaker.wave.2")
                    }
                    Button {
                        store.addQuickAlarm(afterMinutes: 1, title: "测试闹钟", soundID: "chime", speak: true)
                    } label: {
                        Label("1 分钟后响一次（测试）", systemImage: "bell")
                    }
                }

                Section("说明") {
                    Text("闹钟组：一组闹钟一个开关，整组开启或关闭。支持指定时刻、每小时报时、间隔序列（番茄钟）。")
                    Text("快速闹钟：一次性提醒，响过自动消失。")
                    Text("通知排程：iOS 最多保留 64 条待发通知，本 App 排最近 60 条，打开 App 时自动滚动补排。长时间不打开 App，远期闹钟可能需要打开一次补排。")
                    Text("朗读：App 打开或点开通知时朗读标题；锁屏时以通知声音和横幅提醒。")
                }

                Section("OTA 升级") {
                    HStack {
                        Text("当前版本")
                        Spacer()
                        Text("\(updateChecker.currentVersion) (build \(updateChecker.currentBuild))")
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        Task { await updateChecker.check(manual: true) }
                    } label: {
                        HStack {
                            Label("检查更新", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if case .checking = updateChecker.state {
                                ProgressView()
                            }
                        }
                    }
                    switch updateChecker.state {
                    case .upToDate:
                        Label("已经是最新版本", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    case let .available(version, notes, url):
                        VStack(alignment: .leading, spacing: 8) {
                            Label("发现新版本：\(version)", systemImage: "arrow.down.circle.fill")
                                .foregroundStyle(.green)
                            if !notes.isEmpty {
                                Text(notes)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Link(destination: url) {
                                Label("下载新版 IPA", systemImage: "square.and.arrow.down")
                            }
                            Text("下载后用你的签名工具（AltStore / SideStore / ESign / ASSPP）签名安装，数据不会丢。也可以在 AltStore / SideStore 里订阅源地址，之后新版直接在里面更新。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    case let .failed(message):
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    default:
                        EmptyView()
                    }
                }

                Section("关于") {
                    HStack {
                        Text("铃组定时")
                        Spacer()
                        Text("版本 \(updateChecker.currentVersion)").foregroundStyle(.secondary)
                    }
                    Text("为胖总定制，功能参考 ChimeSet 的整组闹钟、整点报时与番茄钟。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .onAppear {
                Task { await store.refreshPermission() }
            }
        }
    }
}
