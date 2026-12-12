import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Bundle

@main
struct WorkCalWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        PaydayWidget()
        HolidayWidget()
        WeekWidget()
        MonthWidget()
    }
}

// MARK: - Edit Widget settings (only used if the widget can't read the app)

struct WorkCalWidgetConfig: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Work Cal"
    static var description = IntentDescription("Only used if this widget can't read your settings from the app.")

    @Parameter(title: "Swap Rota", default: false)
    var swapped: Bool

    @Parameter(title: "Light mode", default: false)
    var lightMode: Bool
}

// MARK: - Timeline (shared by every widget)

struct WorkCalEntry: TimelineEntry {
    let date: Date
    let data: WidgetData
}

struct WorkCalProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WorkCalEntry {
        WorkCalEntry(date: Date(), data: .load())
    }

    func snapshot(for configuration: WorkCalWidgetConfig, in context: Context) async -> WorkCalEntry {
        WorkCalEntry(date: Date(), data: .load(config: configuration))
    }

    func timeline(for configuration: WorkCalWidgetConfig, in context: Context) async -> Timeline<WorkCalEntry> {
        let now = Date()
        let entry = WorkCalEntry(date: now, data: .load(now: now, config: configuration))
        // Redraw just after midnight so "today" moves on. The app also refreshes widgets whenever you change something.
        let midnight = WidgetData.cal.date(byAdding: .day, value: 1, to: WidgetData.cal.startOfDay(for: now))!
        return Timeline(entries: [entry], policy: .after(midnight.addingTimeInterval(60)))
    }
}

// MARK: - Shared pieces

private let shortDateFormat: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_GB")
    f.dateFormat = "EEE d MMM"
    return f
}()

private func shortDate(_ d: Date) -> String { shortDateFormat.string(from: d) }

private func whenText(_ data: WidgetData, _ day: Date) -> String {
    WidgetData.cal.isDate(day, inSameDayAs: data.addDays(data.today, 1)) ? "Tomorrow" : shortDate(day)
}

private func daysBetween(_ a: Date, _ b: Date) -> Int {
    WidgetData.cal.dateComponents([.day], from: a, to: b).day ?? 0
}

/// Card header: small caps title on the left, an icon on the right.
private struct Header: View {
    let title: String
    let icon: String
    let iconColor: Color
    let data: WidgetData
    var body: some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(data.muted)
                .lineLimit(1)
            Spacer(minLength: 4)
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(iconColor)
        }
    }
}

/// Colours for one day tile, shared by the week and month widgets.
private struct Tile {
    let bg: Color
    let text: Color
    let bold: Bool
    let tag: String
}

private func tileFor(_ d: WidgetData, _ day: Date) -> Tile {
    let work = d.isWork(day)
    if d.isHoliday(day) { return Tile(bg: d.redTile, text: d.red, bold: true, tag: "Hol") }
    if d.isPayday(day) { return Tile(bg: d.goldTile, text: d.gold, bold: true, tag: "Pay") }
    if d.isBankHoliday(day) { return Tile(bg: d.tealTile, text: d.teal, bold: true, tag: "BH") }
    if work { return Tile(bg: d.workTile, text: d.workText, bold: true, tag: "") }
    return Tile(bg: d.tile, text: d.fg.opacity(0.85), bold: false, tag: "")
}

extension View {
    fileprivate func card(_ d: WidgetData) -> some View {
        self
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(for: .widget) { d.bg }
            .environment(\.colorScheme, d.light ? .light : .dark)
    }
}

/// Shows the widget. The Holidays widget needs the app's data, so if the widget can't read it,
/// it shows a card explaining what to do instead of made-up numbers.
struct Connected<Content: View>: View {
    let d: WidgetData
    var needsAppData = false
    @ViewBuilder let content: () -> Content
    var body: some View {
        if d.connected || !needsAppData {
            content()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color(hex: "ff9f0a"))
                Spacer(minLength: 0)
                Text("Open Work Cal")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(d.fg)
                Text("This widget can't read your holidays from the app.")
                    .font(.system(size: 12))
                    .foregroundStyle(d.muted)
                    .minimumScaleFactor(0.8)
            }
            .card(d)
        }
    }
}

// MARK: - 1. Today (small)

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "TodayWidget", intent: WorkCalWidgetConfig.self, provider: WorkCalProvider()) { entry in
            Connected(d: entry.data) { TodayView(d: entry.data) }
        }
        .configurationDisplayName("Today")
        .description("Work day or day off, and when your next shift is.")
        .supportedFamilies([.systemSmall])
    }
}

struct TodayView: View {
    let d: WidgetData
    var body: some View {
        let today = d.today
        let work = d.isWork(today)
        let holiday = d.isHoliday(today)
        let change = d.nextChange(from: today)
        let daysAway = daysBetween(today, change)

        let status = holiday ? "On holiday" : work ? "Work day" : "Day off"
        let pill = holiday ? "Enjoy it"
            : work ? "Shift \(d.shiftNumber(today)) of 6"
            : daysAway == 1 ? "Back in tomorrow" : "Back in \(daysAway) days"
        let pillBg = holiday ? d.redTile : work ? d.workTile : d.track
        let pillFg = holiday ? d.red : work ? d.workText : d.fg

        VStack(alignment: .leading, spacing: 0) {
            Header(title: shortDate(today).uppercased(), icon: "calendar", iconColor: d.muted, data: d)
            Spacer(minLength: 4)
            Text(status)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(d.fg)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(pill)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(pillFg)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Capsule().fill(pillBg))
                .padding(.top, 6)
            Spacer(minLength: 4)
            Text(work ? "Next day off" : "Next shift")
                .font(.system(size: 11))
                .foregroundStyle(d.muted)
            HStack(spacing: 5) {
                if !work {
                    Circle().fill(d.work).frame(width: 7, height: 7)
                }
                Text(whenText(d, change))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(d.fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .card(d)
    }
}

// MARK: - 2. Payday (small)

struct PaydayWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "PaydayWidget", intent: WorkCalWidgetConfig.self, provider: WorkCalProvider()) { entry in
            Connected(d: entry.data) { PaydayView(d: entry.data) }
        }
        .configurationDisplayName("Payday")
        .description("Countdown to payday on the 18th.")
        .supportedFamilies([.systemSmall])
    }
}

struct PaydayView: View {
    let d: WidgetData
    var body: some View {
        let cal = WidgetData.cal
        let today = d.today
        let dayNum = cal.component(.day, from: today)
        let thisMonths = cal.date(byAdding: .day, value: 18 - dayNum, to: today)!
        let pay = dayNum <= 18 ? thisMonths : cal.date(byAdding: .month, value: 1, to: thisMonths)!
        let n = daysBetween(today, pay)

        VStack(alignment: .leading, spacing: 0) {
            Header(title: "PAYDAY", icon: "banknote", iconColor: d.gold, data: d)
            Spacer(minLength: 4)
            if n == 0 {
                Text("Today")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(d.gold)
                    .minimumScaleFactor(0.7)
            } else {
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(n)")
                        .font(.system(size: 52, weight: .bold))
                        .foregroundStyle(d.gold)
                    Text(n == 1 ? "day" : "days")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(d.fg)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 4)
            Text(n == 0 ? "It's payday" : "Until payday")
                .font(.system(size: 11))
                .foregroundStyle(d.muted)
            Text(shortDate(pay))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(d.fg)
                .lineLimit(1)
        }
        .card(d)
    }
}

// MARK: - 3. Holidays left (small)

struct HolidayWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "HolidayWidget", intent: WorkCalWidgetConfig.self, provider: WorkCalProvider()) { entry in
            Connected(d: entry.data, needsAppData: true) { HolidayView(d: entry.data) }
        }
        .configurationDisplayName("Holidays left")
        .description("How much of your holiday allowance is left.")
        .supportedFamilies([.systemSmall])
    }
}

struct HolidayView: View {
    let d: WidgetData
    var body: some View {
        let used = d.holidaysUsed
        let left = d.allowance - used
        let barColor = left <= 3 ? Color(hex: "ff453a") : left <= 7 ? Color(hex: "ffd60a") : Color(hex: "34c759")
        let fraction = min(max(Double(left) / Double(d.allowance), 0), 1)

        VStack(alignment: .leading, spacing: 0) {
            Header(title: "HOLIDAYS", icon: "beach.umbrella", iconColor: d.muted, data: d)
            Spacer(minLength: 4)
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text("\(left)")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(d.fg)
                Text("days left")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(d.muted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(d.track)
                    Capsule().fill(barColor).frame(width: geo.size.width * fraction)
                }
            }
            .frame(height: 8)
            .padding(.top, 8)
            Spacer(minLength: 4)
            Text("\(used) of \(d.allowance) booked")
                .font(.system(size: 12))
                .foregroundStyle(d.muted)
                .lineLimit(1)
        }
        .card(d)
    }
}

// MARK: - 4. Next 7 days (medium)

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "WeekWidget", intent: WorkCalWidgetConfig.self, provider: WorkCalProvider()) { entry in
            Connected(d: entry.data) { WeekView(d: entry.data) }
        }
        .configurationDisplayName("Next 7 days")
        .description("Your shifts for the coming week.")
        .supportedFamilies([.systemMedium])
    }
}

private let weekdayShort: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_GB")
    f.dateFormat = "EEE"
    return f
}()

struct WeekView: View {
    let d: WidgetData
    var body: some View {
        let days = (0..<7).map { d.addDays(d.today, $0) }
        let shifts = days.filter { d.isWork($0) && !d.isHoliday($0) }.count

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("NEXT 7 DAYS")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(d.muted)
                Spacer()
                Circle().fill(d.work).frame(width: 7, height: 7)
                Text(shifts == 1 ? "1 shift" : "\(shifts) shifts")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(d.fg)
            }
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                ForEach(days, id: \.self) { day in
                    let tile = tileFor(d, day)
                    let today = d.isToday(day)
                    VStack(spacing: 4) {
                        Text(weekdayShort.string(from: day))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(today ? d.fg : d.muted)
                        Text("\(WidgetData.cal.component(.day, from: day))")
                            .font(.system(size: 16, weight: tile.bold ? .bold : .medium))
                            .foregroundStyle(tile.text)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 12).fill(tile.bg))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(d.blue, lineWidth: today ? 2 : 0)
                            )
                        Text(today ? "Today" : tile.tag.isEmpty ? " " : tile.tag)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(today ? d.blue : tile.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .card(d)
    }
}

// MARK: - 5. Month (large) with ‹ › arrows

/// ‹ and › move by a month; tapping the month name (delta 0) goes back to this month.
struct ChangeMonthIntent: AppIntent {
    static var title: LocalizedStringResource = "Change month"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Change")
    var delta: Int

    init() { delta = 0 }
    init(delta: Int) { self.delta = delta }

    func perform() async throws -> some IntentResult {
        let defaults = SharedStore.defaults
        let current = defaults.integer(forKey: WidgetData.monthOffsetKey)
        let next = delta == 0 ? 0 : min(24, max(-24, current + delta))
        defaults.set(next, forKey: WidgetData.monthOffsetKey)
        return .result()
    }
}

struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "MonthWidget", intent: WorkCalWidgetConfig.self, provider: WorkCalProvider()) { entry in
            Connected(d: entry.data) { MonthView(d: entry.data) }
        }
        .configurationDisplayName("Month")
        .description("This month's rota at a glance. Tap ‹ › to change month.")
        .supportedFamilies([.systemLarge])
    }
}

private let monthTitle: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_GB")
    f.dateFormat = "MMMM yyyy"
    return f
}()

struct MonthView: View {
    let d: WidgetData

    private struct Cell: Identifiable {
        let id: Int
        let date: Date?
    }

    var body: some View {
        let cal = WidgetData.cal
        let thisMonthStart = cal.date(from: cal.dateComponents([.year, .month], from: d.today))!
        let monthStart = cal.date(byAdding: .month, value: d.monthOffset, to: thisMonthStart)!
        let len = cal.range(of: .day, in: .month, for: monthStart)!.count
        let offset = cal.component(.weekday, from: monthStart) - 1 // Sunday first
        let rows = (offset + len + 6) / 7
        let isThisMonth = d.monthOffset == 0
        let firstCounted = isThisMonth ? cal.component(.day, from: d.today) : 1
        let shifts = (firstCounted...len).filter { n in
            let day = d.addDays(monthStart, n - 1)
            return d.isWork(day) && !d.isHoliday(day)
        }.count
        let shiftText = isThisMonth
            ? (shifts == 1 ? "1 shift left" : "\(shifts) shifts left")
            : (shifts == 1 ? "1 shift" : "\(shifts) shifts") + " · tap for today"
        let cells = (0..<(rows * 7)).map { i -> Cell in
            let n = i - offset + 1
            return Cell(id: i, date: (1...len).contains(n) ? d.addDays(monthStart, n - 1) : nil)
        }

        VStack(spacing: 6) {
            HStack(spacing: 8) {
                arrow("chevron.left", delta: -1)
                Button(intent: ChangeMonthIntent(delta: 0)) {
                    VStack(spacing: 1) {
                        Text(monthTitle.string(from: monthStart))
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(d.fg)
                        Text(shiftText)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(d.muted)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                arrow("chevron.right", delta: 1)
            }

            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    Text(["S", "M", "T", "W", "T", "F", "S"][i])
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(i == 0 || i == 6 ? d.weekend : d.muted)
                        .frame(maxWidth: .infinity)
                }
            }

            VStack(spacing: 4) {
                ForEach(0..<rows, id: \.self) { r in
                    HStack(spacing: 4) {
                        ForEach(cells[(r * 7)..<(r * 7 + 7)]) { cell in
                            dayTile(cell.date)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .card(d)
    }

    private func arrow(_ icon: String, delta: Int) -> some View {
        Button(intent: ChangeMonthIntent(delta: delta)) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(d.fg)
                .frame(width: 36, height: 36)
                .background(Circle().fill(d.track))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func dayTile(_ date: Date?) -> some View {
        if let date {
            let tile = tileFor(d, date)
            let today = d.isToday(date)
            VStack(spacing: 0) {
                Text("\(WidgetData.cal.component(.day, from: date))")
                    .font(.system(size: 13, weight: tile.bold || today ? .bold : .medium))
                    .foregroundStyle(tile.text)
                if tile.tag == "BH" {
                    Text("BH")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(tile.text)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 10).fill(tile.bg))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(d.blue, lineWidth: today ? 2 : 0)
            )
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Previews

#Preview(as: .systemSmall) {
    TodayWidget()
} timeline: {
    WorkCalEntry(date: .now, data: .load())
}

#Preview(as: .systemLarge) {
    MonthWidget()
} timeline: {
    WorkCalEntry(date: .now, data: .load())
}
