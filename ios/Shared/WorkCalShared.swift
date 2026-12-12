import SwiftUI
import Security
import WidgetKit

// Code used by both the app and the home-screen widgets.
// This folder is part of both targets in Xcode.
//
// The widgets run separately from the app, so they need a shared place to read the app's
// settings from. Normally that's an App Group, but signing services (Signulous, Sideloadly,
// AltStore) may rename it or not give it to the widget at all. So the app saves its settings
// in two places: the App Group (when it has one) and the keychain. The widgets read whichever
// works, and otherwise fall back to their own Edit Widget settings.

// MARK: - The signing profile this copy was installed with

enum SigningProfile {
    /// The embedded.mobileprovision of the running app or widget, if it has one.
    static let plist: [String: Any]? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                  from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any]
        else { return nil }
        return plist
    }()

    static var entitlements: [String: Any] { plist?["Entitlements"] as? [String: Any] ?? [:] }
    static var teamPrefix: String? { (plist?["ApplicationIdentifierPrefix"] as? [String])?.first }

    static var appGroups: [String] {
        var result = (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String]) ?? []
        result += entitlements["com.apple.security.application-groups"] as? [String] ?? []
        return result.filter { $0.hasPrefix("group.") && !$0.contains("*") }
    }

    static var keychainGroups: [String] {
        entitlements["keychain-access-groups"] as? [String] ?? []
    }
}

// MARK: - Shared storage (App Group)

enum SharedStore {
    /// The App Group set in Xcode. Signing services may rename it, so the one used is worked out below.
    static let defaultGroupID = "group.com.aaiddan.Work-cal"
    static let groupID: String = resolveGroupID()
    static let defaults: UserDefaults = UserDefaults(suiteName: groupID) ?? .standard

    /// True when this copy really has an App Group to save into.
    static var isShared: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil
    }

    static let notesKey = "calendarNotes"
    static let holidayPrefix = "🏖️ Holiday"

    private static let savedKeys = [notesKey, "isLightMode", "workColorHex", "fontSize", "cellSize", "swapped", "holidayAllowance"]
    private static let setupKey = "migratedToAppGroup"

    /// True when the app's data is in an App Group this copy can read (the widgets check this).
    static var hasAppData: Bool { isShared && defaults.bool(forKey: setupKey) }

    /// How many App Groups this copy was given, and how many it can actually open (for Settings).
    static var groupSummary: (listed: Int, usable: Int) {
        let groups = Set([defaultGroupID] + SigningProfile.appGroups)
        let usable = groups.filter { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
        return (SigningProfile.appGroups.count, usable.count)
    }

    private static func resolveGroupID() -> String {
        let fm = FileManager.default
        var seen = Set<String>()
        let candidates = ([defaultGroupID] + SigningProfile.appGroups.sorted()).filter { seen.insert($0).inserted }
        let usable = candidates.filter { fm.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
        // Whichever group already holds the app's data wins, so the widgets read where the app writes.
        if let withData = usable.first(where: { UserDefaults(suiteName: $0)?.bool(forKey: setupKey) == true }) {
            return withData
        }
        return usable.first(where: { $0.localizedCaseInsensitiveContains("work-cal") }) ?? usable.first ?? defaultGroupID
    }

    /// Copies notes and settings into the App Group, once: from older versions (before widgets),
    /// and from a copy that saved them while it couldn't reach the group.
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

    // MARK: Snapshot for the widgets

    /// Saves what the widgets show into the keychain too, then asks the widgets to redraw.
    /// Called by the app whenever any of it changes.
    static func publishAndReload() {
        let d = defaults
        let snap = SharedSnapshot(
            swapped: d.bool(forKey: "swapped"),
            isLightMode: d.bool(forKey: "isLightMode"),
            workColorHex: d.string(forKey: "workColorHex") ?? "34c759",
            holidayAllowance: (d.object(forKey: "holidayAllowance") as? Int) ?? 18,
            notes: loadNotes()
        )
        if let data = try? JSONEncoder().encode(snap) {
            lastKeychainSave = SharedKeychain.write(data)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Whether the last save to the keychain worked (for Settings).
    static var lastKeychainSave = false

    static func readSnapshot() -> SharedSnapshot? {
        guard let data = SharedKeychain.read() else { return nil }
        return try? JSONDecoder().decode(SharedSnapshot.self, from: data)
    }
}

struct SharedSnapshot: Codable {
    var swapped: Bool
    var isLightMode: Bool
    var workColorHex: String
    var holidayAllowance: Int
    var notes: [String: String]
}

// MARK: - Keychain

/// A keychain item the app writes and the widgets read. It's saved under the app's default
/// keychain group and, where the signing allows it, under a team-wide group as well, so the
/// widget can find it even when it isn't given the app's App Group.
enum SharedKeychain {
    private static let service = "WorkCalShared"
    private static let account = "snapshot"

    /// Team-wide keychain groups this copy may use, most likely to be shared first.
    private static var accessGroups: [String] {
        var groups: [String] = []
        let listed = SigningProfile.keychainGroups
        if let prefix = SigningProfile.teamPrefix, listed.contains("\(prefix).*") {
            groups.append("\(prefix).com.aaiddan.Work-cal.shared")
        }
        groups += listed.filter { !$0.contains("*") }.sorted()
        return groups
    }

    private static func baseQuery(group: String?) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if let group { q[kSecAttrAccessGroup as String] = group }
        return q
    }

    @discardableResult
    static func write(_ data: Data) -> Bool {
        var anyWorked = false
        for group in accessGroups.map(Optional.some) + [nil] {
            let query = baseQuery(group: group)
            let attrs: [String: Any] = [
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            ]
            var status = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
            if status == errSecItemNotFound {
                status = SecItemAdd(query.merging(attrs) { $1 } as CFDictionary, nil)
            }
            if status == errSecSuccess { anyWorked = true }
        }
        return anyWorked
    }

    static func read() -> Data? {
        for group in accessGroups.map(Optional.some) + [nil] {
            var query = baseQuery(group: group)
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var out: CFTypeRef?
            if SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess, let data = out as? Data {
                return data
            }
        }
        return nil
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
