import JingleBellCore
import SwiftUI

struct DashboardView: View {
    @ObservedObject var controller: JingleBellController
    var onNavigate: (SidebarTab) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroHeader
                countdownCard
                statusGrid
                quickEffectsCard
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
    }

    private var heroHeader: some View {
        FestiveCard {
            HStack(spacing: 16) {
                Image(systemName: controller.settings.masterOverlayEnabled ? "bell.badge.fill" : "bell.slash.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(controller.settings.masterOverlayEnabled ? ChristmasTheme.warmGold : .secondary)
                    .frame(width: 52, height: 52)
                    .background(ChristmasTheme.evergreen.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text("JingleBell")
                        .font(.largeTitle.weight(.bold))
                    Text("Bring the magic of Christmas to your desktop.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    controller.toggleMasterOverlay()
                } label: {
                    Label(
                        controller.settings.masterOverlayEnabled ? "Overlays Active" : "Overlays Paused",
                        systemImage: controller.settings.masterOverlayEnabled ? "sparkles" : "pause.circle"
                    )
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                }
                .buttonStyle(.borderedProminent)
                .tint(controller.settings.masterOverlayEnabled ? ChristmasTheme.evergreen : ChristmasTheme.festiveRed)
            }
        }
    }

    private var countdownCard: some View {
        let cd = controller.countdown
        return FestiveCard {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Label(cd.isChristmasDay ? "Christmas Day" : "Countdown to December 25, \(cd.targetYear)", systemImage: "calendar.badge.clock")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ChristmasTheme.warmGold)

                    if cd.isChristmasDay {
                        Text("Merry Christmas!")
                            .font(.title.weight(.bold))
                            .foregroundStyle(ChristmasTheme.festiveRed)
                    } else {
                        HStack(spacing: 16) {
                            countdownUnit(cd.days, "Days")
                            countdownUnit(cd.hours, "Hours")
                            countdownUnit(cd.minutes, "Minutes")
                            countdownUnit(cd.seconds, "Seconds")
                        }
                    }
                }
                Spacer()
                Button("Customize") {
                    onNavigate(.countdown)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func countdownUnit(_ val: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(String(format: "%02d", val))
                .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(ChristmasTheme.evergreen)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var statusGrid: some View {
        HStack(spacing: 14) {
            FestiveCard {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Snow & Weather", systemImage: "snowflake")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ChristmasTheme.evergreen)
                    Text(controller.settings.effectiveSnowEnabled ? "Snowing (\(Int(controller.settings.effectiveSnowIntensity * 100))%)" : "Snow Off")
                        .font(.headline)
                    Text("Weather: \(controller.settings.weather.activeEffect.displayName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            FestiveCard {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Winter Animals", systemImage: "hare.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ChristmasTheme.warmGold)
                    Text(controller.settings.animals.isEnabled ? "\(controller.settings.animals.enabledAnimals.count) Species Active" : "Paused")
                        .font(.headline)
                    Text(controller.settings.animals.enabledAnimals.map(\.displayName).sorted().prefix(3).joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            FestiveCard {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Tree & Audio", systemImage: "tree.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ChristmasTheme.festiveRed)
                    Text(controller.settings.tree.isEnabled ? controller.settings.tree.design.displayName : "Tree Hidden")
                        .font(.headline)
                    Text(controller.settings.sounds.mutedAll ? "Sounds: Muted (Safe Default)" : "Sounds: \(Int(controller.settings.sounds.masterVolume * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var quickEffectsCard: some View {
        FestiveCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Quick Desktop Controls")
                    .font(.headline)

                quickRow("Show Desktop Snowfall", icon: "snowflake", isOn: Binding(
                    get: { controller.settings.snowfall.isEnabled },
                    set: { controller.settings.snowfall.isEnabled = $0; controller.commitSettings() }
                ), tab: .snowfall)
                Divider()
                quickRow("Show Winter Animals", icon: "pawprint.fill", isOn: Binding(
                    get: { controller.settings.animals.isEnabled },
                    set: { controller.settings.animals.isEnabled = $0; controller.commitSettings() }
                ), tab: .animals)
                Divider()
                quickRow("Show Christmas Tree", icon: "tree.fill", isOn: Binding(
                    get: { controller.settings.tree.isEnabled },
                    set: { controller.settings.tree.isEnabled = $0; controller.commitSettings() }
                ), tab: .tree)
                Divider()
                quickRow("Show Desktop Countdown Widget", icon: "clock.fill", isOn: Binding(
                    get: { controller.settings.countdown.showDesktopWidget },
                    set: { controller.settings.countdown.showDesktopWidget = $0; controller.commitSettings() }
                ), tab: .countdown)
                Divider()
                quickRow("Show Menu Bar Countdown", icon: "menubar.rectangle", isOn: Binding(
                    get: { controller.settings.countdown.showMenuBarCountdown },
                    set: { controller.settings.countdown.showMenuBarCountdown = $0; controller.commitSettings() }
                ), tab: .countdown)
                Divider()
                quickRow("Weather Effects", icon: "cloud.snow.fill", isOn: Binding(
                    get: { controller.settings.weather.activeEffect != .none },
                    set: { controller.selectWeatherEffect($0 ? .ambientSparkle : .none) }
                ), tab: .weather)
                Divider()
                quickRow("JingleBell Dock Icon Hat", icon: "sparkles", isOn: Binding(
                    get: { controller.settings.santaHats.isEnabled && controller.settings.santaHats.decorateJingleBellDockIcon },
                    set: {
                        controller.settings.santaHats.isEnabled = $0
                        controller.settings.santaHats.decorateJingleBellDockIcon = $0
                        controller.commitSettings()
                    }
                ), tab: .santaHats)
            }
        }
    }

    private func quickRow(_ title: String, icon: String, isOn: Binding<Bool>, tab: SidebarTab) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(isOn.wrappedValue ? ChristmasTheme.evergreen : .secondary)
                .frame(width: 24)
            Text(title)
                .font(.body.weight(.medium))
            Spacer()
            Button("Configure") { onNavigate(tab) }
                .buttonStyle(.borderless)
                .foregroundStyle(ChristmasTheme.evergreen)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(ChristmasTheme.evergreen)
        }
    }
}
