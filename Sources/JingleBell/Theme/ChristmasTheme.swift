import AppKit
import JingleBellCore
import SwiftUI

enum ChristmasTheme {
    static let background = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.055, green: 0.094, blue: 0.071, alpha: 1.0)
            : NSColor(red: 0.984, green: 0.969, blue: 0.933, alpha: 1.0)
    })

    static let cardSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.090, green: 0.145, blue: 0.114, alpha: 1.0)
            : NSColor(red: 1.000, green: 0.996, blue: 0.984, alpha: 1.0)
    })

    static let subtleSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.125, green: 0.192, blue: 0.153, alpha: 1.0)
            : NSColor(red: 0.945, green: 0.922, blue: 0.875, alpha: 1.0)
    })

    static let evergreen = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.247, green: 0.616, blue: 0.420, alpha: 1.0)
            : NSColor(red: 0.094, green: 0.349, blue: 0.220, alpha: 1.0)
    })

    static let warmGold = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.945, green: 0.761, blue: 0.302, alpha: 1.0)
            : NSColor(red: 0.757, green: 0.541, blue: 0.118, alpha: 1.0)
    })

    static let festiveRed = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.890, green: 0.306, blue: 0.333, alpha: 1.0)
            : NSColor(red: 0.761, green: 0.165, blue: 0.204, alpha: 1.0)
    })

    static let cardBorder = Color.primary.opacity(0.08)

    static func colorScheme(for mode: AppearancePreference) -> ColorScheme? {
        switch mode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct FestiveCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ChristmasTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(ChristmasTheme.cardBorder, lineWidth: 1)
            )
    }
}

struct FestiveSectionHeader: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color
    var toggleBinding: Binding<Bool>? = nil

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(tint.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title2.weight(.semibold))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let toggleBinding {
                Toggle("", isOn: toggleBinding)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(ChristmasTheme.evergreen)
            }
        }
    }
}

struct LabeledSliderRow: View {
    let title: String
    let valueLabel: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var onCommit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
            Spacer()
            Slider(value: $value, in: range, onEditingChanged: { editing in
                if !editing { onCommit() }
            })
            .frame(width: 210)
            .tint(ChristmasTheme.evergreen)

            Text(valueLabel)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
        }
    }
}
