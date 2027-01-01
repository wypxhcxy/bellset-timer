import SwiftUI
import UserNotifications

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // App 在前台时也显示横幅并播放声音，同时朗读标题
        if let speech = notification.request.content.userInfo["speech"] as? String, !speech.isEmpty {
            SoundPlayer.shared.speak(speech)
        }
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let speech = response.notification.request.content.userInfo["speech"] as? String, !speech.isEmpty {
            SoundPlayer.shared.speak(speech)
        }
        completionHandler()
    }
}

@main
struct BellSetApp: App {
    @StateObject private var store = Store()
    @StateObject private var updateChecker = UpdateChecker()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(updateChecker)
                .onAppear {
                    store.requestPermission()
                    store.cleanupPastQuickAlarms()
                    store.rescheduleNotifications()
                    updateChecker.autoCheckIfNeeded()
                }
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        store.cleanupPastQuickAlarms()
                        store.rescheduleNotifications()
                        Task { await store.refreshPermission() }
                    }
                }
        }
    }
}
