import AppKit
import SwiftUI
import UserNotifications

@main
struct DaylineApp: App {
    @NSApplicationDelegateAdaptor private var delegate: DaylineDelegate
    @StateObject private var store = ScheduleStore()
    @StateObject private var editor = TaskEditorController()

    var body: some Scene {
        MenuBarExtra {
            PlannerView(store: store, editor: editor)
                .environment(\.locale, plannerLocale)
        } label: {
            StatusLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}

final class DaylineDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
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
        if !store.schedule.preferences.enabled {
            Image(systemName: "pause.circle")
                .accessibilityLabel("Dayline paused")
        } else if store.schedule.isActive(.focus), let focus = store.schedule.focus, !focus.isFinished {
            Label(clockText(focus.remaining(at: store.now)), systemImage: focus.isPaused ? "pause.circle" : "timer")
                .monospacedDigit()
                .accessibilityLabel("Dayline focus timer")
        } else {
            Image(nsImage: DaylineMark.menuBarImage)
                .accessibilityLabel("Dayline")
        }
    }
}

let plannerLocale = Locale(identifier: "en_US")

func clockText(_ time: TimeInterval) -> String {
    let seconds = Int(ceil(time))
    return String(format: "%02d:%02d", seconds / 60, seconds % 60)
}
