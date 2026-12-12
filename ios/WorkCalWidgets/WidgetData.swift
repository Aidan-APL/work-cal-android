import SwiftUI

/// A snapshot of the app's saved data, read fresh each time the widgets are drawn.
struct WidgetData {
    let today: Date            // local midnight
    let notes: [String: String]
    let swapped: Bool
    let light: Bool
    let workHex: String
    let allowance: Int
    let monthOffset: Int
    /// False when the widget can't read the app's settings and is using its own Edit Widget settings.
    let connected: Bool

    static let monthOffsetKey = "widgetMonthOffset"

    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.locale = Locale(identifier: "en_GB")
        return c
    }()

    /// Reads the app's settings: from the App Group if the widget has it, otherwise from the
    /// keychain copy the app saves, otherwise from this widget's own Edit Widget settings.
    static func load(now: Date = Date(), config: WorkCalWidgetConfig? = nil) -> WidgetData {
        let today = cal.startOfDay(for: now)
        let offset = SharedStore.defaults.integer(forKey: monthOffsetKey)
        if SharedStore.hasAppData {
            let d = SharedStore.defaults
            return WidgetData(
                today: today,
                notes: SharedStore.loadNotes(),
                swapped: d.bool(forKey: "swapped"),
                light: d.bool(forKey: "isLightMode"),
                workHex: d.string(forKey: "workColorHex") ?? "34c759",
                allowance: max(1, (d.object(forKey: "holidayAllowance") as? Int) ?? 18),
                monthOffset: offset,
                connected: true
            )
        }
        if let snap = SharedStore.readSnapshot() {
            return WidgetData(
                today: today,
                notes: snap.notes,
                swapped: snap.swapped,
                light: snap.isLightMode,
                workHex: snap.workColorHex,
                allowance: max(1, snap.holidayAllowance),
                monthOffset: offset,
                connected: true
            )
        }
        return WidgetData(
            today: today,
            notes: [:],
            swapped: config?.swapped ?? false,
            light: config?.lightMode ?? false,
            workHex: "34c759",
            allowance: 18,
            monthOffset: offset,
            connected: false
        )
    }

    // MARK: Days

    func addDays(_ day: Date, _ n: Int) -> Date {
        Self.cal.date(byAdding: .day, value: n, to: day)!
    }

    private func ymd(_ day: Date) -> (Int, Int, Int) {
        let c = Self.cal.dateComponents([.year, .month, .day], from: day)
        return (c.year!, c.month!, c.day!)
    }

    /// Same "yyyy-MM-dd" key the app uses for notes.
    func key(_ day: Date) -> String {
        let (y, m, d) = ymd(day)
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// The app works out the rota on UTC-midnight dates, so convert before asking.
    private func utc(_ day: Date) -> Date {
        let (y, m, d) = ymd(day)
        return WorkRotation.utcCalendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    func isWork(_ day: Date) -> Bool { WorkRotation.isWorkDay(utc(day), swapped: swapped) }
    func isHoliday(_ day: Date) -> Bool { notes[key(day)]?.hasPrefix(SharedStore.holidayPrefix) == true }
    func isBankHoliday(_ day: Date) -> Bool {
        let (y, m, d) = ymd(day)
        return isWork(day) && UKBankHolidays.isBankHoliday(year: y, month: m, day: d)
    }
    func isPayday(_ day: Date) -> Bool { Self.cal.component(.day, from: day) == 18 }
    func isToday(_ day: Date) -> Bool { Self.cal.isDate(day, inSameDayAs: today) }

    /// Which shift of the 6 in this run [day] is, counting back over the Saturday gap.
    func shiftNumber(_ day: Date) -> Int {
        var n = 1
        var prev = addDays(day, -1)
        for _ in 0..<7 {
            if isWork(prev) {
                n += 1
            } else if Self.cal.component(.weekday, from: prev) == 7 && isWork(addDays(prev, -1)) {
                // Saturday off in the middle of a run: keep counting
            } else {
                break
            }
            prev = addDays(prev, -1)
        }
        return min(n, 6)
    }

    /// The next day that's different from [from]: the next shift on a day off, or the next day off on a work day.
    func nextChange(from: Date) -> Date {
        let working = isWork(from)
        var day = addDays(from, 1)
        var i = 0
        while isWork(day) == working && i < 30 { day = addDays(day, 1); i += 1 }
        return day
    }

    var holidaysUsed: Int { notes.values.filter { $0.hasPrefix(SharedStore.holidayPrefix) }.count }

    // MARK: Colours (matching the app and the Android widgets)

    var work: Color { Color(hex: workHex) }
    var bg: Color { light ? .white : Color(hex: "1d2036") }
    var fg: Color { light ? Color(hex: "12131a") : .white }
    var muted: Color { light ? Color(hex: "5c6070") : Color(hex: "a3a8bd") }
    var tile: Color { light ? Color(hex: "12131a").opacity(0.05) : Color.white.opacity(0.06) }
    var track: Color { light ? Color(hex: "12131a").opacity(0.08) : Color.white.opacity(0.10) }
    var workTile: Color { work.opacity(0.18) }
    var workText: Color { light ? Color(hex: workHex, scale: 0.5) : work }
    var gold: Color { light ? Color(hex: "8a6400") : Color(hex: "ffd60a") }
    var goldTile: Color { Color(hex: "ffd60a").opacity(0.18) }
    var teal: Color { light ? Color(hex: "0b5d80") : Color(hex: "5ac8fa") }
    var tealTile: Color { Color(hex: "5ac8fa").opacity(0.18) }
    var red: Color { light ? Color(hex: "a1150c") : Color(hex: "ff6961") }
    var redTile: Color { Color(hex: "ff453a").opacity(0.2) }
    var blue: Color { Color(hex: "0a84ff") }
    var weekend: Color { light ? Color(hex: "b3261e") : Color(hex: "ff8a80") }
}

extension Color {
    /// A darker (scale < 1) version of a hex colour, for readable text on light backgrounds.
    init(hex: String, scale: Double) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&int)
        self.init(
            red: Double((int >> 16) & 0xFF) / 255 * scale,
            green: Double((int >> 8) & 0xFF) / 255 * scale,
            blue: Double(int & 0xFF) / 255 * scale
        )
    }
}
