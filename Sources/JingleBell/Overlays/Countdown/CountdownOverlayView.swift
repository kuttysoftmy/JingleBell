import JingleBellCore
import SwiftUI

struct CountdownOverlayView: View {
    @ObservedObject var controller: JingleBellController

    var body: some View {
        let cd = controller.countdown
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color(red: 0.98, green: 0.82, blue: 0.35))
                Text(cd.isChristmasDay ? "MERRY CHRISTMAS!" : "CHRISTMAS \(cd.targetYear)")
                    .font(.caption.weight(.bold))
                    .tracking(1.1)
                    .foregroundStyle(Color(red: 0.99, green: 0.94, blue: 0.82))
            }

            if cd.isChristmasDay {
                Text("Joy & Peace Today")
                    .font(.headline)
                    .foregroundStyle(.white)
            } else {
                HStack(spacing: 10) {
                    unitPill(value: cd.days, label: "DAYS")
                    unitPill(value: cd.hours, label: "HRS")
                    unitPill(value: cd.minutes, label: "MIN")
                    unitPill(value: cd.seconds, label: "SEC")
                }
            }

            if controller.isRepositionMode {
                Text("Drag Widget")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.yellow)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.22, blue: 0.14).opacity(0.90),
                    Color(red: 0.10, green: 0.14, blue: 0.12).opacity(0.92)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    controller.isRepositionMode
                        ? Color.yellow.opacity(0.85)
                        : Color(red: 0.95, green: 0.78, blue: 0.32).opacity(0.50),
                    lineWidth: controller.isRepositionMode ? 2 : 1.2
                )
        )
        .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
        .frame(width: 248, height: 96)
    }

    private func unitPill(value: Int, label: String) -> some View {
        VStack(spacing: 1) {
            Text(String(format: "%02d", value))
                .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(Color(red: 0.85, green: 0.90, blue: 0.84).opacity(0.75))
        }
        .frame(minWidth: 42)
    }
}
