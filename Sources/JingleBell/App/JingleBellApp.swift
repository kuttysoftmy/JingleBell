import AppKit
import JingleBellCore
import SwiftUI

enum SidebarTab: String, CaseIterable, Identifiable {
    case dashboard
    case snowfall
    case animals
    case tree
    case santaHats
    case countdown
    case weather
    case sounds
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .snowfall: return "Snowfall"
        case .animals: return "Animals"
        case .tree: return "Christmas Tree"
        case .santaHats: return "Santa Hats"
        case .countdown: return "Countdown"
        case .weather: return "Weather Effects"
        case .sounds: return "Sounds"
        case .settings: return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: return "sparkles.rectangle.stack"
        case .snowfall: return "snowflake"
        case .animals: return "hare.fill"
        case .tree: return "tree.fill"
        case .santaHats: return "gift.fill"
        case .countdown: return "calendar.badge.clock"
        case .weather: return "cloud.snow.fill"
        case .sounds: return "speaker.wave.2.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

final class JingleBellAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct JingleBellApp: App {
    @NSApplicationDelegateAdaptor(JingleBellAppDelegate.self) private var appDelegate
    @StateObject private var controller: JingleBellController
    private let overlayManager: OverlayManager
    @State private var selectedTab: SidebarTab? = .dashboard
    @State private var didBootstrap = false
    @Environment(\.openWindow) private var openWindow

    init() {
        let ctrl = JingleBellController()
        _controller = StateObject(wrappedValue: ctrl)
        self.overlayManager = OverlayManager(controller: ctrl)
    }

    var body: some Scene {
        Window("JingleBell", id: "main") {
            JingleBellMainView(controller: controller, selection: $selectedTab)
                .preferredColorScheme(ChristmasTheme.colorScheme(for: controller.settings.appearance))
                .frame(minWidth: 840, minHeight: 580)
                .onAppear {
                    bootstrapIfNeeded()
                }
        }
        .defaultSize(width: 980, height: 670)

        MenuBarExtra {
            MenuBarView(
                controller: controller,
                onOpenSettings: { openSettingsWindow() },
                onQuit: { quitApp() }
            )
            .preferredColorScheme(ChristmasTheme.colorScheme(for: controller.settings.appearance))
            .onAppear {
                bootstrapIfNeeded()
            }
        } label: {
            HStack(spacing: 4) {
                Image(nsImage: JingleBellMenuBarIcon.image(enabled: controller.settings.masterOverlayEnabled))
                    .accessibilityLabel("JingleBell")
                if controller.settings.countdown.showMenuBarCountdown {
                    Text(controller.countdown.menuBarCompactLabel)
                        .font(.caption.monospacedDigit())
                }
            }
        }
        .menuBarExtraStyle(.window)
    }

    private func bootstrapIfNeeded() {
        guard !didBootstrap else { return }
        didBootstrap = true
        overlayManager.syncAllOverlays()
        controller.soundEngine.sync(with: controller.settings.sounds)

        if controller.settings.startMinimizedToMenuBar {
            DispatchQueue.main.async {
                for win in NSApp.windows where win.title == "JingleBell" {
                    win.close()
                }
            }
        }
    }

    private func openSettingsWindow() {
        NSApp.setActivationPolicy(.regular)
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }

    private func quitApp() {
        controller.soundEngine.stopAll()
        overlayManager.hideAll()
        NSApplication.shared.terminate(nil)
    }
}

struct JingleBellMainView: View {
    @ObservedObject var controller: JingleBellController
    @Binding var selection: SidebarTab?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Wonderland") {
                    tabRow(.dashboard)
                    tabRow(.snowfall)
                    tabRow(.animals)
                    tabRow(.tree)
                    tabRow(.santaHats)
                    tabRow(.countdown)
                    tabRow(.weather)
                }
                Section("Audio & System") {
                    tabRow(.sounds)
                    tabRow(.settings)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 195, ideal: 215, max: 245)
        } detail: {
            Group {
                switch selection ?? .dashboard {
                case .dashboard:
                    DashboardView(controller: controller) { dest in selection = dest }
                case .snowfall:
                    SnowfallSettingsView(controller: controller)
                case .animals:
                    AnimalsSettingsView(controller: controller)
                case .tree:
                    TreeSettingsView(controller: controller)
                case .santaHats:
                    SantaHatsSettingsView(controller: controller)
                case .countdown:
                    CountdownSettingsView(controller: controller)
                case .weather:
                    WeatherSettingsView(controller: controller)
                case .sounds:
                    SoundsSettingsView(controller: controller)
                case .settings:
                    GeneralSettingsView(controller: controller)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func tabRow(_ tab: SidebarTab) -> some View {
        Label(tab.title, systemImage: tab.systemImage)
            .tag(tab)
    }
}
