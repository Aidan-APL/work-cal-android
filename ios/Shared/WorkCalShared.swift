import SwiftUI

// Code used by both the app and the home-screen widgets.
// This folder is part of both targets in Xcode.

// MARK: - Shared storage (App Group)
// The app and the widgets can only see the same saved data through an App Group.
enum SharedStore {
    /// The App Group set in Xcode. Sideloading tools (Sideloadly, AltStore) re-sign the app with
    /// your own Apple ID and often rename this group, so the one actually used is worked out below.
    static let defaultGroupID = "group.com.aaiddan.Work-cal"
    static let groupID: String = resolveGroupID()
    static let defaults: UserDefaults = UserDefaults(suiteName: groupID) ?? .standard

    /// True when this copy of the app really has the App Group, so the widgets can see its data.
    static var isShared: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil
    }

    static let notesKey = "calendarNotes"
    static let holidayPrefix = "🏖️ Holiday"

    private static let savedKeys = [notesKey, "isLightMode", "workColorHex", "fontSize", "cellSize", "swapped", "holidayAllowance"]

    private static let setupKey = "migratedToAppGroup"

    /// True when the app has already set up its data in the shared group (the widgets check this).
    static var hasAppData: Bool { isShared && defaults.bool(forKey: setupKey) }

    private static func resolveGroupID() -> String {
        let fm = FileManager.default
        // Every group this copy may use, in the same order in the app and the widgets.
        var seen = Set<String>()
        let candidates = ([defaultGroupID] + signedAppGroups().sorted()).filter { seen.insert($0).inserted }
        let usable = candidates.filter { fm.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
        // Signers such as Signulous grant several groups with their own names, and the app and
        // the widgets may not list them the same way. Whichever group already holds the app's
        // data wins, so the widgets always end up reading the same place the app writes to.
        if let withData = usable.first(where: { UserDefaults(suiteName: $0)?.bool(forKey: setupKey) == true }) {
            return withData
        }
        return usable.first(where: { $0.localizedCaseInsensitiveContains("work-cal") }) ?? usable.first ?? defaultGroupID
    }

    /// The App Groups this copy was signed with: AltStore lists them in Info.plist, and every
    /// sideloaded copy carries them in its embedded.mobileprovision.
    private static func signedAppGroups() -> [String] {
        var result: [String] = []
        if let alt = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            result += alt
        }
        if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
           let data = try? Data(contentsOf: url),
           let start = data.range(of: Data("<?xml".utf8)),
           let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
           let plist = try? PropertyListSerialization.propertyList(
               from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
           let entitlements = plist["Entitlements"] as? [String: Any],
           let groups = entitlements["com.apple.security.application-groups"] as? [String] {
            result += groups
        }
        return result.filter { $0.hasPrefix("group.") && !$0.contains("*") }
    }

    /// Copies notes and settings into the App Group, once: from older versions (before widgets),
    /// and from a sideloaded copy that saved them while it couldn't reach the group.
    static func migrateIfNeeded() {
        let shared = defaults
        guard shared !== UserDefaults.standard, !shared.bool(forKey: setupKey) else { return }
        var sources: [UserDefaults] = []
        if groupID != defaultGroupID, let stranded = UserDefaults(suiteName: defaultGroupID) {
            sources.append(stranded) // newer, so it goes first
        }
        sources.append(.standard)
        for key in savedKeys where shared.object(forKey: key) == nil {
            if let value = sources.lazy.compactMap({ $0.object(forKey: key) }).first {
                shared.set(value, forKey: key)
            }
        }
        shared.set(true, forKey: setupKey)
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
