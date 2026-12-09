import AppKit
import JingleBellCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var controller: JingleBellController
    var onOpenSettings: () -> Void
    var onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "bell.badge.fill")
                    .font(.title3)
                    .foregroundStyle(ChristmasTheme.warmGold)
                    .frame(width: 32, height: 32)
                    .background(ChristmasTheme.evergreen.opacity(0.18))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text("JingleBell")
                        .font(.headline)
                    Text(controller.countdown.formattedBannerText)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { controller.settings.masterOverlayEnabled },
                    set: { _ in controller.toggleMasterOverlay() }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(ChristmasTheme.evergreen)
            }

            Divider()

            VStack(spacing: 6) {
                quickToggle("Show Snowfall", icon: "snowflake", isOn: Binding(
                    get: { controller.settings.snowfall.isEnabled },
                    set: { controller.settings.snowfall.isEnabled = $0; controller.commitSettings() }
                ))
                quickToggle("Show Animals", icon: "hare.fill", isOn: Binding(
                    get: { controller.settings.animals.isEnabled },
                    set: { controller.settings.animals.isEnabled = $0; controller.commitSettings() }
                ))
                quickToggle("Show Christmas Tree", icon: "tree.fill", isOn: Binding(
                    get: { controller.settings.tree.isEnabled },
                    set: { controller.settings.tree.isEnabled = $0; controller.commitSettings() }
                ))
                quickToggle("Show Desktop Countdown", icon: "clock.fill", isOn: Binding(
                    get: { controller.settings.countdown.showDesktopWidget },
                    set: { controller.settings.countdown.showDesktopWidget = $0; controller.commitSettings() }
                ))
                quickToggle("Menu Bar Countdown", icon: "menubar.rectangle", isOn: Binding(
                    get: { controller.settings.countdown.showMenuBarCountdown },
                    set: { controller.settings.countdown.showMenuBarCountdown = $0; controller.commitSettings() }
                ))
                quickToggle("Mute All Sounds", icon: "speaker.slash.fill", isOn: Binding(
                    get: { controller.settings.sounds.mutedAll },
                    set: { controller.settings.sounds.mutedAll = $0; controller.commitSettings() }
                ))
            }

            HStack(spacing: 8) {
                Button("Melt Snow") {
                    controller.meltAccumulatedSnow()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Clear Snow") {
                    controller.clearAccumulatedSnow()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Divider()

            HStack {
                Button {
                    onOpenSettings()
                } label: {
                    Label("Open JingleBell", systemImage: "macwindow")
                }
                .buttonStyle(.borderedProminent)
                .tint(ChristmasTheme.evergreen)

                Spacer()

                Button("Quit") {
                    onQuit()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .frame(width: 280)
    }

    private func quickToggle(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label(title, systemImage: icon)
                .font(.subheadline)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .tint(ChristmasTheme.evergreen)
    }
}
