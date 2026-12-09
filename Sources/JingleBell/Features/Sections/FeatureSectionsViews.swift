import JingleBellCore
import SwiftUI

struct SnowfallSettingsView: View {
    @ObservedObject var controller: JingleBellController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FestiveCard {
                    FestiveSectionHeader(
                        title: "Desktop Snowfall",
                        subtitle: "Core Animation layered snowfall rendered efficiently over your desktop.",
                        systemImage: "snowflake",
                        tint: ChristmasTheme.evergreen,
                        toggleBinding: Binding(
                            get: { controller.settings.snowfall.isEnabled },
                            set: { controller.settings.snowfall.isEnabled = $0; controller.commitSettings() }
                        )
                    )
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Snow Physics & Depth")
                            .font(.headline)

                        LabeledSliderRow(
                            title: "Snow Intensity",
                            valueLabel: "\(Int(controller.settings.snowfall.intensity * 100))%",
                            value: $controller.settings.snowfall.intensity,
                            range: 0.1...1.0
                        ) { controller.commitSettings() }

                        LabeledSliderRow(
                            title: "Falling Speed",
                            valueLabel: String(format: "%.1fx", controller.settings.snowfall.speed),
                            value: $controller.settings.snowfall.speed,
                            range: 0.2...2.5
                        ) { controller.commitSettings() }

                        LabeledSliderRow(
                            title: "Wind Drift",
                            valueLabel: windLabel(controller.settings.snowfall.windDirection),
                            value: $controller.settings.snowfall.windDirection,
                            range: -1.0...1.0
                        ) { controller.commitSettings() }

                        Toggle("Enable Foreground & Background Depth Layers", isOn: Binding(
                            get: { controller.settings.snowfall.depthLayersEnabled },
                            set: { controller.settings.snowfall.depthLayersEnabled = $0; controller.commitSettings() }
                        ))
                        .tint(ChristmasTheme.evergreen)
                    }
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Snow Accumulation & Melting")
                            .font(.headline)

                        Toggle("Settle Snow on Dock & Desktop Bottom Edges", isOn: Binding(
                            get: { controller.settings.snowfall.accumulateOnDesktopAndDock },
                            set: { controller.settings.snowfall.accumulateOnDesktopAndDock = $0; controller.commitSettings() }
                        ))
                        .tint(ChristmasTheme.evergreen)

                        LabeledSliderRow(
                            title: "Max Drift Depth",
                            valueLabel: "\(Int(controller.settings.snowfall.maxAccumulationDepth)) pt",
                            value: $controller.settings.snowfall.maxAccumulationDepth,
                            range: 8...56
                        ) { controller.commitSettings() }

                        Toggle("Auto-Melt Slowly When Snowfall Stops", isOn: Binding(
                            get: { controller.settings.snowfall.autoMeltGradually },
                            set: { controller.settings.snowfall.autoMeltGradually = $0; controller.commitSettings() }
                        ))
                        .tint(ChristmasTheme.evergreen)

                        HStack(spacing: 10) {
                            Button {
                                controller.meltAccumulatedSnow()
                            } label: {
                                Label("Melt Snow Gradually", systemImage: "sun.max.fill")
                            }
                            .buttonStyle(.bordered)

                            Button(role: .destructive) {
                                controller.clearAccumulatedSnow()
                            } label: {
                                Label("Clear Snow Now", systemImage: "trash")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
    }

    private func windLabel(_ v: Double) -> String {
        if abs(v) < 0.08 { return "Calm" }
        return v > 0 ? "East \(Int(v * 100))%" : "West \(Int(abs(v) * 100))%"
    }
}

struct AnimalsSettingsView: View {
    @ObservedObject var controller: JingleBellController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FestiveCard {
                    FestiveSectionHeader(
                        title: "Christmas Animals",
                        subtitle: "Animated winter companions strolling along the bottom of your desktop.",
                        systemImage: "hare.fill",
                        tint: ChristmasTheme.warmGold,
                        toggleBinding: Binding(
                            get: { controller.settings.animals.isEnabled },
                            set: { controller.settings.animals.isEnabled = $0; controller.commitSettings() }
                        )
                    )
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Select Winter Companions")
                            .font(.headline)

                        ForEach(AnimalKind.allCases) { animal in
                            Toggle(animal.displayName, isOn: Binding(
                                get: { controller.settings.animals.enabledAnimals.contains(animal) },
                                set: { _ in controller.toggleAnimal(animal) }
                            ))
                            .tint(ChristmasTheme.evergreen)
                        }
                    }
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Activity & Crowd")
                            .font(.headline)

                        LabeledSliderRow(
                            title: "Movement Speed & Frequency",
                            valueLabel: String(format: "%.1fx", controller.settings.animals.frequency),
                            value: $controller.settings.animals.frequency,
                            range: 0.3...2.0
                        ) { controller.commitSettings() }

                        Stepper(
                            "Simultaneous Animals: \(controller.settings.animals.maxSimultaneous)",
                            value: Binding(
                                get: { controller.settings.animals.maxSimultaneous },
                                set: { controller.settings.animals.maxSimultaneous = $0; controller.commitSettings() }
                            ),
                            in: 1...6
                        )
                    }
                }
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
    }
}

struct TreeSettingsView: View {
    @ObservedObject var controller: JingleBellController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FestiveCard {
                    FestiveSectionHeader(
                        title: "Animated Christmas Tree",
                        subtitle: "Procedural festive tree with twinkling lights, star, ornaments, and gift boxes.",
                        systemImage: "tree.fill",
                        tint: ChristmasTheme.evergreen,
                        toggleBinding: Binding(
                            get: { controller.settings.tree.isEnabled },
                            set: { controller.settings.tree.isEnabled = $0; controller.commitSettings() }
                        )
                    )
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Style & Size")
                            .font(.headline)

                        Picker("Tree Design", selection: Binding(
                            get: { controller.settings.tree.design },
                            set: { controller.settings.tree.design = $0; controller.commitSettings() }
                        )) {
                            ForEach(TreeDesign.allCases) { d in
                                Text(d.displayName).tag(d)
                            }
                        }

                        Picker("Tree Size", selection: Binding(
                            get: { controller.settings.tree.size },
                            set: { controller.settings.tree.size = $0; controller.commitSettings() }
                        )) {
                            ForEach(TreeSize.allCases) { s in
                                Text(s.displayName).tag(s)
                            }
                        }
                        .pickerStyle(.segmented)

                        Divider()

                        Toggle("Twinkling Lights", isOn: Binding(
                            get: { controller.settings.tree.twinklingLights },
                            set: { controller.settings.tree.twinklingLights = $0; controller.commitSettings() }
                        ))
                        Toggle("Glowing Star on Top", isOn: Binding(
                            get: { controller.settings.tree.showStar },
                            set: { controller.settings.tree.showStar = $0; controller.commitSettings() }
                        ))
                        Toggle("Decorative Ornaments", isOn: Binding(
                            get: { controller.settings.tree.showOrnaments },
                            set: { controller.settings.tree.showOrnaments = $0; controller.commitSettings() }
                        ))
                        Toggle("Gift Boxes Underneath", isOn: Binding(
                            get: { controller.settings.tree.showGiftBoxes },
                            set: { controller.settings.tree.showGiftBoxes = $0; controller.commitSettings() }
                        ))
                    }
                    .tint(ChristmasTheme.evergreen)
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Desktop Placement")
                            .font(.headline)
                        Text("Drag the Christmas Tree anywhere on your desktop at any time, or jump to a corner preset.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 10) {
                            Button("Bottom Right") {
                                controller.settings.tree.normalizedX = 0.88
                                controller.settings.tree.normalizedY = 0.14
                                controller.commitSettings()
                            }
                            .buttonStyle(.bordered)

                            Button("Bottom Left") {
                                controller.settings.tree.normalizedX = 0.08
                                controller.settings.tree.normalizedY = 0.14
                                controller.commitSettings()
                            }
                            .buttonStyle(.bordered)

                            Button("Top Right") {
                                controller.settings.tree.normalizedX = 0.88
                                controller.settings.tree.normalizedY = 0.84
                                controller.commitSettings()
                            }
                            .buttonStyle(.bordered)

                            Spacer()
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
    }
}

struct SantaHatsSettingsView: View {
    @ObservedObject var controller: JingleBellController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FestiveCard {
                    FestiveSectionHeader(
                        title: "JingleBell Icon Hat",
                        subtitle: "Keep your macOS Dock completely clean; optionally add a Santa hat to JingleBell's own icon.",
                        systemImage: "sparkles",
                        tint: ChristmasTheme.festiveRed,
                        toggleBinding: Binding(
                            get: { controller.settings.santaHats.isEnabled && controller.settings.santaHats.decorateJingleBellDockIcon },
                            set: {
                                controller.settings.santaHats.isEnabled = $0
                                controller.settings.santaHats.decorateJingleBellDockIcon = $0
                                controller.commitSettings()
                            }
                        )
                    )
                }

                FestiveCard {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Clean Dock Policy & macOS SIP Note")
                                .font(.subheadline.weight(.semibold))
                            Text("To keep your macOS Dock uncluttered and avoid overlaying third-party Dock icons, JingleBell does not display hats across the Dock. You can optionally display a festive Santa hat on JingleBell's own app icon above.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
    }
}

struct CountdownSettingsView: View {
    @ObservedObject var controller: JingleBellController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FestiveCard {
                    FestiveSectionHeader(
                        title: "Christmas Countdown",
                        subtitle: "Live local-timezone countdown to December 25.",
                        systemImage: "calendar.badge.clock",
                        tint: ChristmasTheme.warmGold
                    )
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(controller.countdown.formattedBannerText)
                            .font(.title.weight(.bold))
                            .foregroundStyle(ChristmasTheme.evergreen)

                        Divider()

                        Toggle("Show Floating Desktop Countdown Widget", isOn: Binding(
                            get: { controller.settings.countdown.showDesktopWidget },
                            set: { controller.settings.countdown.showDesktopWidget = $0; controller.commitSettings() }
                        ))
                        .tint(ChristmasTheme.evergreen)

                        Toggle("Show Live Countdown in Menu Bar", isOn: Binding(
                            get: { controller.settings.countdown.showMenuBarCountdown },
                            set: { controller.settings.countdown.showMenuBarCountdown = $0; controller.commitSettings() }
                        ))
                        .tint(ChristmasTheme.evergreen)

                        Text("Drag the floating Countdown widget anywhere on your desktop — its position is saved automatically and avoids overlapping the Christmas Tree or macOS desktop widgets.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack {
                            Button("Top Left") {
                                controller.settings.countdown.normalizedX = 0.04
                                controller.settings.countdown.normalizedY = 0.90
                                controller.commitSettings()
                            }
                            .buttonStyle(.bordered)

                            Button("Top Right") {
                                controller.settings.countdown.normalizedX = 0.96
                                controller.settings.countdown.normalizedY = 0.90
                                controller.commitSettings()
                            }
                            .buttonStyle(.bordered)

                            Button("Bottom Left") {
                                controller.settings.countdown.normalizedX = 0.04
                                controller.settings.countdown.normalizedY = 0.14
                                controller.commitSettings()
                            }
                            .buttonStyle(.bordered)

                            Spacer()
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
    }
}

struct WeatherSettingsView: View {
    @ObservedObject var controller: JingleBellController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FestiveCard {
                    FestiveSectionHeader(
                        title: "Weather Effects",
                        subtitle: "Select atmospheric winter overlays. Rain & snow remain separate unless Mixed is explicitly chosen.",
                        systemImage: "cloud.snow.fill",
                        tint: ChristmasTheme.evergreen
                    )
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("Active Weather Effect", selection: Binding(
                            get: { controller.settings.weather.activeEffect },
                            set: { controller.selectWeatherEffect($0) }
                        )) {
                            ForEach(WeatherEffectKind.allCases) { kind in
                                Text(kind.displayName).tag(kind)
                            }
                        }

                        Divider()

                        LabeledSliderRow(
                            title: "Rain Intensity",
                            valueLabel: "\(Int(controller.settings.weather.rainIntensity * 100))%",
                            value: $controller.settings.weather.rainIntensity,
                            range: 0.1...1.0
                        ) { controller.commitSettings() }

                        LabeledSliderRow(
                            title: "Winter Wind Intensity",
                            valueLabel: "\(Int(controller.settings.weather.windIntensity * 100))%",
                            value: $controller.settings.weather.windIntensity,
                            range: 0.1...1.0
                        ) { controller.commitSettings() }

                        LabeledSliderRow(
                            title: "Ambient Sparkle Intensity",
                            valueLabel: "\(Int(controller.settings.weather.sparkleIntensity * 100))%",
                            value: $controller.settings.weather.sparkleIntensity,
                            range: 0.1...1.0
                        ) { controller.commitSettings() }
                    }
                }
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
    }
}
