import ServiceManagement
import SwiftUI

struct ModuleSettingsView: View {
    @ObservedObject var store: ScheduleStore
    let close: () -> Void
    @LocalState private var loginStatus = SMAppService.mainApp.status
    @LocalState private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Modules", close: close)

            Toggle(isOn: Binding(
                get: { store.schedule.preferences.enabled },
                set: { store.setEnabled($0) }
            )) {
                HStack(spacing: 11) {
                    DaylineLogo(size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dayline").font(.system(size: 14, weight: .semibold))
                        Text(store.schedule.preferences.enabled ? "Running in your menu bar" : "Paused")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .toggleStyle(ModuleSwitchStyle())
            .padding(12)
            .glassPanel(cornerRadius: 14)
            .disabled(!store.canEdit)

            VStack(spacing: 0) {
                module(.planner, title: "Planner", icon: "calendar", summary: "Weekly view and tasks")
                Divider().padding(.leading, 50)
                module(.focus, title: "Focus", icon: "timer", summary: "Countdown in the menu bar")
                Divider().padding(.leading, 50)
                module(.reminders, title: "Reminders", icon: "bell.fill", summary: "Time block and focus alerts")
                if store.schedule.reminders {
                    HStack {
                        Text("Remind me").font(.subheadline)
                        Spacer()
                        Picker("Remind me", selection: Binding(
                            get: { store.schedule.preferences.reminderLead },
                            set: { store.setReminderLead($0) }
                        )) {
                            ForEach(ReminderLead.allCases) { lead in
                                Text(lead.name).tag(lead)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                    }
                    .padding(.leading, 50)
                    .padding(.trailing, 12)
                    .padding(.bottom, 10)
                    .disabled(!store.schedule.isEnabled(.planner) || !store.canEdit)
                }
            }
            .glassPanel(cornerRadius: 14)
            .sectionCaption("Modules")

            if store.authorization == .denied {
                Label("Allow Dayline notifications in System Settings.", systemImage: "bell.slash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 0) {
                Toggle(isOn: Binding(
                    get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                    set: setLogin
                )) {
                    HStack(spacing: 11) {
                        IconTile(symbol: "power", color: .secondary, size: 28)
                        Text("Open at login").font(.subheadline.weight(.semibold))
                    }
                }
                .toggleStyle(ModuleSwitchStyle())
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                if loginStatus == .requiresApproval {
                    Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                        .buttonStyle(.link)
                        .font(.caption)
                        .padding(.leading, 50)
                        .padding(.bottom, 9)
                }
            }
            .glassPanel(cornerRadius: 14)
            .sectionCaption("General")

            if let loginError {
                Text(loginError).font(.caption).foregroundStyle(.red)
            }

            HStack {
                Text(versionText).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Quit Dayline") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .keyboardShortcut("q", modifiers: .command)
            }
        }
        .padding(16)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginStatus = SMAppService.mainApp.status
        }
    }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        return version.map { "Dayline \($0)" } ?? "Dayline"
    }

    private func module(_ module: DaylineModule, title: String, icon: String, summary: String) -> some View {
        Toggle(isOn: Binding(
            get: { store.schedule.isEnabled(module) },
            set: { store.setModule(module, enabled: $0) }
        )) {
            HStack(spacing: 11) {
                IconTile(symbol: icon, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(summary).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 9)
        }
        .toggleStyle(ModuleSwitchStyle())
        .padding(.horizontal, 11)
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
                            .shadow(color: .black.opacity(0.2), radius: 1, y: 0.5)
                            .padding(3)
                    }
                    .animation(.snappy(duration: 0.2), value: configuration.isOn)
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
