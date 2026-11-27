import AppKit
import SwiftUI
import UserNotifications

@main
struct VaqtApp: App {
    @NSApplicationDelegateAdaptor private var delegate: VaqtDelegate
    @StateObject private var store = ScheduleStore()

    var body: some Scene {
        MenuBarExtra {
            PlannerView(store: store)
        } label: {
            StatusLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}

final class VaqtDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

private struct StatusLabel: View {
    @ObservedObject var store: ScheduleStore

    var body: some View {
        if let focus = store.schedule.focus, !focus.isFinished {
            Label(clockText(focus.remaining(at: store.now)), systemImage: "timer")
                .monospacedDigit()
                .accessibilityLabel("Vaqt, fokus taymeri")
        } else {
            Image(systemName: "clock")
                .accessibilityLabel("Vaqt")
        }
    }
}

func clockText(_ time: TimeInterval) -> String {
    let seconds = Int(ceil(time))
    return String(format: "%02d:%02d", seconds / 60, seconds % 60)
}
