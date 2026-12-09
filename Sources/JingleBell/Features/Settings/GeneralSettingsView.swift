import JingleBellCore
import SwiftUI

struct GeneralSettingsView: View {
    @ObservedObject var controller: JingleBellController
    @State private var confirmReset = false

    private var appVersion: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(ver) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FestiveCard {
                    FestiveSectionHeader(
                        title: "General Settings",
                        subtitle: "Display targeting, battery performance, startup, and appearance.",
                        systemImage: "gearshape.fill",
                        tint: ChristmasTheme.evergreen
                    )
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Overlay Behavior & Multi-Monitor")
                            .font(.headline)

                        Picker("Overlay Layer Level", selection: Binding(
                            get: { controller.settings.overlayPlacement },
                            set: { controller.settings.overlayPlacement = $0; controller.commitSettings() }
                        )) {
                            ForEach(OverlayWindowPlacement.allCases) { p in
                                Text(p.displayName).tag(p)
                            }
                        }

                        Picker("Multi-Monitor Mode", selection: Binding(
                            get: { controller.settings.multiMonitorMode },
                            set: { controller.settings.multiMonitorMode = $0; controller.commitSettings() }
                        )) {
                            ForEach(MultiMonitorMode.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }

                        Picker("Animation Quality", selection: Binding(
                            get: { controller.settings.animationQuality },
                            set: { controller.settings.animationQuality = $0; controller.commitSettings() }
                        )) {
                            ForEach(AnimationQuality.allCases) { q in
                                Text(q.displayName).tag(q)
                            }
                        }
                        .pickerStyle(.segmented)

                        Toggle("Low-Power Mode (Reduces Particle Density & Frame Rate)", isOn: Binding(
                            get: { controller.settings.lowPowerMode },
                            set: { controller.settings.lowPowerMode = $0; controller.commitSettings() }
                        ))
                        .tint(ChristmasTheme.evergreen)
                    }
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Startup & Appearance")
                            .font(.headline)

                        Toggle("Launch JingleBell at Login", isOn: Binding(
                            get: { controller.settings.launchAtLogin },
                            set: { controller.setLaunchAtLogin($0) }
                        ))
                        .tint(ChristmasTheme.evergreen)

                        if let err = controller.launchAtLoginError {
                            Text(err)
                                .font(.caption)
                                .foregroundStyle(ChristmasTheme.warmGold)
                        }

                        Toggle("Start Minimized to Menu Bar", isOn: Binding(
                            get: { controller.settings.startMinimizedToMenuBar },
                            set: { controller.settings.startMinimizedToMenuBar = $0; controller.commitSettings() }
                        ))
                        .tint(ChristmasTheme.evergreen)

                        Picker("Appearance", selection: Binding(
                            get: { controller.settings.appearance },
                            set: { controller.settings.appearance = $0; controller.commitSettings() }
                        )) {
                            ForEach(AppearancePreference.allCases) { a in
                                Text(a.displayName).tag(a)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Reset Defaults")
                                    .font(.headline)
                                Text("Restores snowfall, animals, tree, countdown, sounds, and placement.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Reset Defaults", role: .destructive) {
                                confirmReset = true
                            }
                            .buttonStyle(.bordered)
                        }
                        Divider()
                        Text("JingleBell v\(appVersion) — Native macOS Swift & AppKit Desktop Experience.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("macOS Limitation Note: Standard macOS overlay windows do not appear over other applications' dedicated full-screen Spaces, and SIP protects third-party Dock icons from direct modification.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
        .confirmationDialog("Reset all JingleBell settings to defaults?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset Defaults", role: .destructive) {
                controller.resetToDefaults()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}
