import JingleBellCore
import SwiftUI

struct SoundsSettingsView: View {
    @ObservedObject var controller: JingleBellController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FestiveCard {
                    FestiveSectionHeader(
                        title: "Christmas Sound Effects",
                        subtitle: "All sounds are muted by default so audio never plays unexpectedly.",
                        systemImage: "speaker.wave.2.fill",
                        tint: ChristmasTheme.warmGold
                    )
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Toggle("Mute All Audio", isOn: Binding(
                                get: { controller.settings.sounds.mutedAll },
                                set: {
                                    controller.settings.sounds.mutedAll = $0
                                    controller.commitSettings()
                                }
                            ))
                            .tint(ChristmasTheme.festiveRed)

                            Spacer()

                            Button("Mute & Stop All") {
                                controller.muteAllSounds()
                            }
                            .buttonStyle(.bordered)
                        }

                        LabeledSliderRow(
                            title: "Master Volume",
                            valueLabel: "\(Int(controller.settings.sounds.masterVolume * 100))%",
                            value: $controller.settings.sounds.masterVolume,
                            range: 0.0...1.0
                        ) { controller.commitSettings() }
                    }
                }

                FestiveCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Individual Sound Channels")
                            .font(.headline)

                        soundRow(
                            kind: .christmasBells,
                            isOn: Binding(
                                get: { controller.settings.sounds.bellsEnabled },
                                set: { controller.settings.sounds.bellsEnabled = $0; controller.commitSettings() }
                            )
                        )
                        Divider()
                        soundRow(
                            kind: .winterWind,
                            isOn: Binding(
                                get: { controller.settings.sounds.windEnabled },
                                set: { controller.settings.sounds.windEnabled = $0; controller.commitSettings() }
                            )
                        )
                        Divider()
                        soundRow(
                            kind: .snowFootsteps,
                            isOn: Binding(
                                get: { controller.settings.sounds.footstepsEnabled },
                                set: { controller.settings.sounds.footstepsEnabled = $0; controller.commitSettings() }
                            )
                        )
                        Divider()
                        soundRow(
                            kind: .festiveChime,
                            isOn: Binding(
                                get: { controller.settings.sounds.notificationChimeEnabled },
                                set: { controller.settings.sounds.notificationChimeEnabled = $0; controller.commitSettings() }
                            )
                        )
                    }
                }
            }
            .padding(24)
        }
        .background(ChristmasTheme.background)
    }

    private func soundRow(kind: ChristmasSoundKind, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Toggle(kind.displayName, isOn: isOn)
                .tint(ChristmasTheme.evergreen)
            Spacer()
            Button {
                controller.previewSound(kind)
            } label: {
                Label("Preview", systemImage: "play.fill")
            }
            .buttonStyle(.bordered)
        }
    }
}
