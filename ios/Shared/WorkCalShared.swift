import SwiftUI

// Code used by both the app and the home-screen widgets.
// This folder is part of both targets in Xcode.

// MARK: - Shared storage (App Group)
// The app and the widgets can only see the same saved data through an App Group.
enum SharedStore {
    static let groupID = "group.com.aaiddan.Work-cal"
    static let defaults: UserDefaults = UserDefaults(suiteName: groupID) ?? .standard

    static let notesKey = "calendarNotes"
    static let holidayPrefix = "🏖️ Holiday"

    /// Copies notes and settings saved by older versions (before widgets) into the App Group, once.
    static func migrateIfNeeded() {
        let shared = defaults
        guard shared !== UserDefaults.standard, !shared.bool(forKey: "migratedToAppGroup") else { return }
        let old = UserDefaults.standard
        for key in [notesKey, "isLightMode", "workColorHex", "fontSize", "cellSize", "swapped", "holidayAllowance"] {
            if shared.object(forKey: key) == nil, let value = old.object(forKey: key) {
                shared.set(value, forKey: key)
            }
        }
        shared.set(true, forKey: "migratedToAppGroup")
    }

    static func loadNotes() -> [String: String] {
        guard let data = defaults.data(forKey: notesKey),
              let decoded = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return decoded
    }

    static func saveNotes(_ notes: [String: String]) {
        if let data = try? JSONEncoder().encode(notes) {
            defaults.set(data, forKey: notesKey)
        }
    }
}

// MARK: - Work Rotation Logic
// Pattern: Wed, Thu, Fri, [Sat OFF], Sun, Mon, Tue -> 7 days off -> repeat
// Anchor: Wednesday 4th March 2026 = day 0 of cycle
struct WorkRotation {
    static var utcCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    static let anchorDate: Date = {
        var components = DateComponents()
        components.year = 2026
        components.month = 3
        components.day = 4
        components.hour = 0
        components.minute = 0
        components.second = 0
        components.timeZone = TimeZone(identifier: "UTC")
        return Calendar(identifier: .gregorian).date(from: components)!
    }()

    static let cycleLength = 14
    // 0=Wed,1=Thu,2=Fri,3=Sat(OFF),4=Sun,5=Mon,6=Tue,7-13=week off
    static let workPositions: Set<Int> = [0, 1, 2, 4, 5, 6]

    static func isWorkDay(_ date: Date) -> Bool {
        let targetComponents = utcCalendar.dateComponents([.year, .month, .day], from: date)
        let targetMidnight = utcCalendar.date(from: targetComponents)!
        let diff = utcCalendar.dateComponents([.day], from: anchorDate, to: targetMidnight).day ?? 0
        let pos = ((diff % cycleLength) + cycleLength) % cycleLength
        return workPositions.contains(pos)
    }

    /// When swapped, you work the other week (Saturdays still off).
    static func isWorkDay(_ date: Date, swapped: Bool) -> Bool {
        swapped ? (!isSaturday(date) && !isWorkDay(date)) : isWorkDay(date)
    }

    static func isSaturday(_ date: Date) -> Bool {
        return utcCalendar.component(.weekday, from: date) == 7
    }
}

// MARK: - UK Bank Holidays (England & Wales)
struct UKBankHolidays {
    static let dates: Set<String> = [
        // 2025
        "2025-01-01", // New Year's Day
        "2025-04-18", // Good Friday
        "2025-04-21", // Easter Monday
        "2025-05-05", // Early May bank holiday
        "2025-05-26", // Spring bank holiday
        "2025-08-25", // Summer bank holiday
        "2025-12-25", // Christmas Day
        "2025-12-26", // Boxing Day
        // 2026
        "2026-01-01", // New Year's Day
        "2026-04-03", // Good Friday
        "2026-04-06", // Easter Monday
        "2026-05-04", // Early May bank holiday
        "2026-05-25", // Spring bank holiday
        "2026-08-31", // Summer bank holiday
        "2026-12-25", // Christmas Day
        "2026-12-28", // Boxing Day (substitute)
        // 2027
        "2027-01-01", // New Year's Day
        "2027-03-26", // Good Friday
        "2027-03-29", // Easter Monday
        "2027-05-03", // Early May bank holiday
        "2027-05-31", // Spring bank holiday
        "2027-08-30", // Summer bank holiday
        "2027-12-27", // Christmas Day (substitute)
        "2027-12-28", // Boxing Day (substitute)
    ]

    static func isBankHoliday(year: Int, month: Int, day: Int) -> Bool {
        let key = String(format: "%04d-%02d-%02d", year, month, day)
        return dates.contains(key)
    }
}

// MARK: - Color Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
