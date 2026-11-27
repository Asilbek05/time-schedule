import ServiceManagement
import SwiftUI

struct ModuleSettingsView: View {
    @ObservedObject var store: ScheduleStore
    let close: () -> Void
    @LocalState private var loginStatus = SMAppService.mainApp.status
    @LocalState private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageHeader(title: "Modules", close: close)
            Toggle(isOn: Binding(
                get: { store.schedule.preferences.enabled },
                set: { store.setEnabled($0) }
            )) {
                HStack(spacing: 9) {
                    Image(systemName: "power")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 29, height: 29)
                        .foregroundStyle(daylineAccent)
                        .background(daylineAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    Text("Dayline").font(.headline)
                }
            }
            .toggleStyle(ModuleSwitchStyle())
            .padding(10)
            .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 11))
            .disabled(!store.canEdit)

            VStack(spacing: 0) {
                module(.planner, title: "Planner", icon: "calendar", summary: "Weekly view and time blocks")
                Divider().padding(.leading, 37)
                module(.focus, title: "Focus", icon: "timer", summary: "Countdown in the menu bar")
                Divider().padding(.leading, 37)
                module(.reminders, title: "Reminders", icon: "bell", summary: "Time block and focus alerts")
                if store.schedule.reminders {
                    Picker("Remind me", selection: Binding(
                        get: { store.schedule.preferences.reminderLead },
                        set: { store.setReminderLead($0) }
                    )) {
                        ForEach(ReminderLead.allCases) { lead in
                            Text(lead.name).tag(lead)
                        }
                    }
                    .padding(.top, 5)
                    .padding(.bottom, 9)
                    .padding(.leading, 37)
                    .disabled(!store.schedule.isEnabled(.planner) || !store.canEdit)
                }
            }

            if store.authorization == .denied {
                Text("Allow Dayline notifications in System Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()
            Toggle("Open at login", isOn: Binding(
                get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                set: setLogin
            ))
            .toggleStyle(ModuleSwitchStyle())
            if loginStatus == .requiresApproval {
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(.link)
            }
            if let loginError {
                Text(loginError).font(.caption).foregroundStyle(.red)
            }
            Button("Quit Dayline") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.bordered)
        }
        .padding(18)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginStatus = SMAppService.mainApp.status
        }
    }

    private func module(_ module: DaylineModule, title: String, icon: String, summary: String) -> some View {
        Toggle(isOn: Binding(
            get: { store.schedule.isEnabled(module) },
            set: { store.setModule(module, enabled: $0) }
        )) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(daylineAccent)
                    .frame(width: 27)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(summary).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)
        }
        .toggleStyle(ModuleSwitchStyle())
        .disabled(!store.canEdit || (module == .reminders && store.isChangingReminders))
    }

    private func setLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = "Couldn’t change this setting. Open Dayline from Applications and try again."
        }
        loginStatus = SMAppService.mainApp.status
    }
}

private struct ModuleSwitchStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 12) {
                configuration.label
                Spacer(minLength: 6)
                Capsule()
                    .fill(configuration.isOn ? daylineAccent : Color.primary.opacity(0.22))
                    .frame(width: 34, height: 19)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(.white)
                            .frame(width: 13, height: 13)
                            .padding(3)
                    }
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.55)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}
