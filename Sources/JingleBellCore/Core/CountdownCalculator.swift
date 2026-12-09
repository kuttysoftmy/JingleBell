import Foundation

public struct ChristmasCountdown: Equatable, Sendable {
    public let targetYear: Int
    public let targetDate: Date
    public let days: Int
    public let hours: Int
    public let minutes: Int
    public let seconds: Int
    public let isChristmasDay: Bool

    public var menuBarCompactLabel: String {
        if isChristmasDay {
            return "Merry Christmas!"
        }
        if days > 0 {
            return "\(days)d \(hours)h"
        }
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    public var formattedBannerText: String {
        if isChristmasDay {
            return "Today is Christmas Day!"
        }
        return "\(days)d \(hours)h \(minutes)m \(seconds)s"
    }
}

public struct CountdownCalculator: Sendable {
    public init() {}

    public func calculate(from now: Date, calendar: Calendar = .current) -> ChristmasCountdown {
        let nowComps = calendar.dateComponents([.year, .month, .day], from: now)
        let currentYear = nowComps.year ?? 2026

        if nowComps.month == 12 && nowComps.day == 25 {
            let todayStart = calendar.startOfDay(for: now)
            return ChristmasCountdown(
                targetYear: currentYear,
                targetDate: todayStart,
                days: 0,
                hours: 0,
                minutes: 0,
                seconds: 0,
                isChristmasDay: true
            )
        }

        let targetYear: Int
        if let month = nowComps.month, let day = nowComps.day, (month == 12 && day > 25) {
            targetYear = currentYear + 1
        } else {
            targetYear = currentYear
        }

        var targetComps = DateComponents()
        targetComps.year = targetYear
        targetComps.month = 12
        targetComps.day = 25
        targetComps.hour = 0
        targetComps.minute = 0
        targetComps.second = 0

        let targetDate = calendar.date(from: targetComps) ?? now
        let diff = calendar.dateComponents([.day, .hour, .minute, .second], from: now, to: targetDate)

        return ChristmasCountdown(
            targetYear: targetYear,
            targetDate: targetDate,
            days: max(0, diff.day ?? 0),
            hours: max(0, diff.hour ?? 0),
            minutes: max(0, diff.minute ?? 0),
            seconds: max(0, diff.second ?? 0),
            isChristmasDay: false
        )
    }
}
