import SwiftUI
import Combine
import WidgetKit

// WorkRotation, UKBankHolidays and Color(hex:) are in Shared/WorkCalShared.swift

// MARK: - App Theme
class AppTheme: ObservableObject {
    @AppStorage("isLightMode", store: SharedStore.defaults) var isLightMode: Bool = false
    @AppStorage("workColorHex", store: SharedStore.defaults) var workColorHex: String = "34c759"
    @AppStorage("fontSize", store: SharedStore.defaults) var fontSize: Double = 15
    @AppStorage("cellSize", store: SharedStore.defaults) var cellSize: Double = 1.0

    var workColor: Color { Color(hex: workColorHex) }

    var bgPrimary: Color { isLightMode ? Color(hex: "f2f2f7") : Color(hex: "111118") }
    var bgSecondary: Color { isLightMode ? Color(hex: "ffffff") : Color(hex: "0d0d1a") }
    var bgCard: Color { isLightMode ? Color(hex: "ffffff") : Color(hex: "1e1e35") }
    var bgCell: Color { isLightMode ? Color(hex: "e8e8ed") : Color.white.opacity(0.04) }
    var bgHeader: Color { isLightMode ? Color(hex: "f2f2f7") : Color.white.opacity(0.03) }
    var textPrimary: Color { isLightMode ? Color(hex: "000000") : Color.white }
    var textSecondary: Color { isLightMode ? Color(hex: "3c3c43").opacity(0.6) : Color.white.opacity(0.4) }
    var textMuted: Color { isLightMode ? Color(hex: "3c3c43").opacity(0.4) : Color.white.opacity(0.25) }
    var border: Color { isLightMode ? Color(hex: "3c3c43").opacity(0.15) : Color.white.opacity(0.08) }
    var buttonBg: Color { isLightMode ? Color(hex: "3c3c43").opacity(0.1) : Color.white.opacity(0.08) }
}

// MARK: - Data Model
struct DayNote: Codable, Identifiable {
    var id: String // "yyyy-MM-dd"
    var text: String
}

class CalendarStore: ObservableObject {
    @Published var notes: [String: String] = [:] {
        didSet { save() }
    }

    init() {
        SharedStore.migrateIfNeeded()
        load()
    }

    func key(for date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: date)
    }

    func note(for date: Date) -> String { notes[key(for: date)] ?? "" }
    func hasNote(for date: Date) -> Bool { !note(for: date).isEmpty }

    func save(text: String, for date: Date) {
        let k = key(for: date)
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            notes.removeValue(forKey: k)
        } else {
            notes[k] = text
        }
    }

    private func save() {
        SharedStore.saveNotes(notes)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func load() {
        notes = SharedStore.loadNotes()
    }
}

// MARK: - Main View
struct ContentView: View {
    @StateObject private var store = CalendarStore()
    @StateObject private var theme = AppTheme()
    @State private var displayDate = Date()
    @State private var selectedDate: Date? = nil
    @State private var showNoteSheet = false
    @State private var showSettings = false
    @AppStorage("swapped", store: SharedStore.defaults) private var swapped = false
    @AppStorage("holidayAllowance", store: SharedStore.defaults) private var holidayAllowance: Int = 18
    @State private var showAllowanceEditor = false
    @State private var allowanceInput: String = ""
    @State private var dragOffset: CGFloat = 0
    @State private var slideOffset: CGFloat = 0
    @State private var calendarID: Int = 0

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [theme.bgPrimary, theme.bgSecondary],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                headerView
                dayLabelsView
                calendarGridView
                    .id(calendarID)
                    .offset(x: dragOffset)
                    .gesture(
                        DragGesture()
                            .onChanged { val in
                                if abs(val.translation.width) > abs(val.translation.height) {
                                    dragOffset = val.translation.width * 0.4
                                }
                            }
                            .onEnded { val in
                                let threshold: CGFloat = 50
                                if val.translation.width < -threshold {
                                    slideToMonth(next: true)
                                } else if val.translation.width > threshold {
                                    slideToMonth(next: false)
                                } else {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        dragOffset = 0
                                    }
                                }
                            }
                    )
                legendView
                holidayCounterView
                notesListView
            }
        }
        .onChange(of: swapped) { WidgetCenter.shared.reloadAllTimelines() }
        .onChange(of: holidayAllowance) { WidgetCenter.shared.reloadAllTimelines() }
        .onChange(of: theme.isLightMode) { WidgetCenter.shared.reloadAllTimelines() }
        .onChange(of: theme.workColorHex) { WidgetCenter.shared.reloadAllTimelines() }
        .sheet(isPresented: $showNoteSheet) {
            if let date = selectedDate {
                NoteSheet(date: date, store: store, theme: theme)
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(theme: theme)
                .presentationDetents([.fraction(0.92)])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: Header
    var headerView: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayDate.formatted(.dateTime.year()))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(theme.textSecondary)
                        .tracking(0.5)
                    Text(displayDate.formatted(.dateTime.month(.wide)))
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                }
                Spacer()
                HStack(spacing: 8) {
                    Button(action: { slideToMonth(next: false) }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(theme.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(theme.buttonBg)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(theme.border, lineWidth: 1))
                    }
                    Button(action: { slideToMonth(next: true) }) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(theme.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(theme.buttonBg)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(theme.border, lineWidth: 1))
                    }
                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(theme.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(theme.buttonBg)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(theme.border, lineWidth: 1))
                    }
                }
            }

            // Today + Swap row
            HStack(spacing: 8) {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) { displayDate = Date() }
                }) {
                    Text("Today")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(theme.textSecondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(theme.buttonBg)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
                }

                Button(action: { UIImpactFeedbackGenerator(style: .light).impactOccurred(); withAnimation(.easeInOut(duration: 0.2)) { swapped.toggle() } }) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Swap Rota")
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundColor(swapped ? theme.workColor : theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(swapped ? theme.workColor.opacity(0.15) : theme.buttonBg)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(swapped ? theme.workColor.opacity(0.4) : theme.border, lineWidth: 1))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .background(theme.bgHeader)
        .overlay(Rectangle().frame(height: 1).foregroundColor(theme.border), alignment: .bottom)
    }

    // MARK: Day Labels
    var dayLabelsView: some View {
        let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        return HStack(spacing: 0) {
            ForEach(days, id: \.self) { d in
                Text(d)
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundColor(d == "Sun" || d == "Sat" ? Color.red.opacity(0.5) : theme.textMuted)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    // MARK: Calendar Grid
    var calendarGridView: some View {
        let cells = buildCalendarCells()
        let cellHeight = 44.0 * theme.cellSize
        let spacing = max(1.0, 3.0 * theme.cellSize)
        let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: 7)
        return LazyVGrid(columns: columns, spacing: spacing) {
            ForEach(cells, id: \.id) { cell in
                DayCell(
                    day: cell.day,
                    date: cell.date,
                    isToday: cell.isToday,
                    isWork: cell.isWork,
                    isPayday: cell.isPayday,
                    isBankHoliday: cell.isBankHoliday,
                    isHoliday: cell.isHoliday,
                    hasNote: cell.date.map { store.hasNote(for: $0) } ?? false,
                    workColor: theme.workColor,
                    isLightMode: theme.isLightMode,
                    fontSize: theme.fontSize,
                    cellHeight: cellHeight,
                    onTap: {
                        if let d = cell.date {
                            selectedDate = d
                            showNoteSheet = true
                        }
                    }
                )
            }
        }
        .padding(.horizontal, max(4, 16 * theme.cellSize))
        .padding(.bottom, 8)
    }

    struct CalendarCell: Identifiable {
        let id: Int
        let day: Int?
        let date: Date?
        let isToday: Bool
        let isWork: Bool
        let isPayday: Bool
        let isBankHoliday: Bool
        let isHoliday: Bool
    }

    func buildCalendarCells() -> [CalendarCell] {
        let localCal = Calendar(identifier: .gregorian)
        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(identifier: "UTC")!

        let year = localCal.component(.year, from: displayDate)
        let month = localCal.component(.month, from: displayDate)
        let firstOfMonth = localCal.date(from: DateComponents(year: year, month: month, day: 1))!
        let firstWeekday = (localCal.component(.weekday, from: firstOfMonth) - 1 + 7) % 7
        let daysInMonth = localCal.range(of: .day, in: .month, for: firstOfMonth)!.count
        let totalCells = Int(ceil(Double(firstWeekday + daysInMonth) / 7.0)) * 7

        return (0..<totalCells).map { idx in
            let day = idx - firstWeekday + 1
            let isValid = day >= 1 && day <= daysInMonth

            var utcComponents = DateComponents()
            utcComponents.year = year
            utcComponents.month = month
            utcComponents.day = isValid ? day : 1
            utcComponents.timeZone = TimeZone(identifier: "UTC")
            let date: Date? = isValid ? utcCal.date(from: utcComponents) : nil

            let isToday = date.map { localCal.isDateInToday($0) } ?? false
            let isWork: Bool = date.map { d in
                WorkRotation.isWorkDay(d, swapped: swapped)
            } ?? false

            let isPayday = isValid && day == 18
            let isBankHoliday = isValid && isWork && UKBankHolidays.isBankHoliday(year: year, month: month, day: day)
            let isHoliday = isValid && (date.map { store.note(for: $0).hasPrefix(SharedStore.holidayPrefix) } ?? false)
            return CalendarCell(id: idx, day: isValid ? day : nil, date: date, isToday: isToday, isWork: isWork, isPayday: isPayday, isBankHoliday: isBankHoliday, isHoliday: isHoliday)
        }
    }




    // MARK: Legend
    var legendView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                LegendItem(color: theme.workColor, label: "Work", textColor: theme.textMuted)
                LegendItem(color: theme.bgCell, label: "Day off", textColor: theme.textMuted)
                LegendItem(color: Color(hex: "FFD60A"), label: "Payday", textColor: theme.textMuted)
                LegendItem(color: Color(hex: "5AC8FA"), label: "Bank Holiday", textColor: theme.textMuted)
                LegendItem(color: Color(hex: "ff3b30"), label: "Holiday", textColor: theme.textMuted)
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 8)
    }

    // MARK: Holiday Counter
    var holidayCounterView: some View {
        let used = store.notes.values.filter { $0.hasPrefix(SharedStore.holidayPrefix) }.count
        let remaining = holidayAllowance - used
        let progress = min(Double(used) / Double(max(holidayAllowance, 1)), 1.0)

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                // Icon
                Text("🏖️")
                    .font(.system(size: 20))

                // Labels
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Holiday Allowance")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(theme.textPrimary)
                        Spacer()
                        Text("\(used) / \(holidayAllowance) used")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(theme.textSecondary)
                    }
                    // Progress bar
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.white.opacity(0.08))
                                .frame(height: 6)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(
                                    remaining <= 3
                                        ? Color(hex: "ff3b30")
                                        : remaining <= 7
                                            ? Color(hex: "FFD60A")
                                            : Color(hex: "34c759")
                                )
                                .frame(width: geo.size.width * progress, height: 6)
                                .animation(.easeInOut(duration: 0.3), value: progress)
                        }
                    }
                    .frame(height: 6)
                }

                // Remaining badge — tappable
                Button(action: {
                    allowanceInput = "\(holidayAllowance)"
                    showAllowanceEditor = true
                }) {
                    VStack(spacing: 1) {
                        Text("\(remaining)")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(remaining <= 3 ? Color(hex: "ff3b30") : .white)
                        Text("left")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.4))
                    }
                    .frame(width: 44)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.15), lineWidth: 1))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(theme.bgHeader)
            .overlay(
                Rectangle()
                    .frame(height: 1)
                    .foregroundColor(theme.border),
                alignment: .bottom
            )
        }
        .alert("Set Holiday Allowance", isPresented: $showAllowanceEditor) {
            TextField("Number of days", text: $allowanceInput)
                .keyboardType(.numberPad)
            Button("Save") {
                if let val = Int(allowanceInput), val > 0 {
                    holidayAllowance = val
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enter your total holiday allowance in days")
        }
    }

    // MARK: Notes List
    var notesListView: some View {
        let cal = Calendar(identifier: .gregorian)
        let year = cal.component(.year, from: displayDate)
        let month = cal.component(.month, from: displayDate)
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"

        let monthNotes = notes(year: year, month: month, cal: cal, fmt: fmt)

        return VStack(alignment: .center, spacing: 0) {
            Text("NOTES THIS MONTH")
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.8)
                .foregroundColor(theme.textMuted)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)

            if monthNotes.isEmpty {
                Text("Tap any day to add a note")
                    .font(.system(size: 14))
                    .foregroundColor(theme.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(monthNotes, id: \.0) { date, text in
                            NoteRow(date: date, text: text) {
                                selectedDate = date
                                showNoteSheet = true
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    func notes(year: Int, month: Int, cal: Calendar, fmt: DateFormatter) -> [(Date, String)] {
        return store.notes.compactMap { key, text in
            guard let date = fmt.date(from: key) else { return nil }
            let y = cal.component(.year, from: date)
            let m = cal.component(.month, from: date)
            guard y == year && m == month else { return nil }
            return (date, text)
        }.sorted { $0.0 < $1.0 }
    }

    func prevMonth() {
        let cal = Calendar(identifier: .gregorian)
        displayDate = cal.date(byAdding: .month, value: -1, to: displayDate) ?? displayDate
    }

    func nextMonth() {
        let cal = Calendar(identifier: .gregorian)
        displayDate = cal.date(byAdding: .month, value: 1, to: displayDate) ?? displayDate
    }

    func slideToMonth(next: Bool) {
        let impact = UIImpactFeedbackGenerator(style: .medium)
        impact.impactOccurred()
        let screenWidth: CGFloat = 400
        // Slide current month out
        withAnimation(.easeIn(duration: 0.2)) {
            dragOffset = next ? -screenWidth : screenWidth
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            // Change month instantly while off-screen
            if next { nextMonth() } else { prevMonth() }
            calendarID += 1
            dragOffset = next ? screenWidth : -screenWidth
            // Slide new month in
            withAnimation(.easeOut(duration: 0.25)) {
                dragOffset = 0
            }
        }
    }
}

// MARK: - Day Cell
struct DayCell: View {
    let day: Int?
    let date: Date?
    let isToday: Bool
    let isWork: Bool
    let isPayday: Bool
    let isBankHoliday: Bool
    let isHoliday: Bool
    let hasNote: Bool
    let workColor: Color
    let isLightMode: Bool
    let fontSize: Double
    let cellHeight: Double
    let onTap: () -> Void

    @State private var isPulsing = false

    var body: some View {
        Button(action: {
            let impact = UIImpactFeedbackGenerator(style: .light)
            impact.impactOccurred()
            onTap()
        }) {
            ZStack {
                // Today pulse ring
                if isToday {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(hex: "0a84ff").opacity(isPulsing ? 0 : 0.5), lineWidth: isPulsing ? 6 : 1)
                        .scaleEffect(isPulsing ? 1.25 : 1.0)
                        .animation(.easeOut(duration: 1.5).repeatForever(autoreverses: false), value: isPulsing)
                }

                RoundedRectangle(cornerRadius: 10)
                    .fill(backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(borderColor, lineWidth: isToday ? 2 : 1)
                    )

                VStack(spacing: 2) {
                    if let d = day {
                        Text("\(d)")
                            .font(.system(size: fontSize, weight: isToday || isWork ? .bold : .regular))
                            .foregroundColor(textColor)
                    }
                    if isBankHoliday {
                        Text("BH")
                            .font(.system(size: 6, weight: .bold))
                            .foregroundColor(Color(hex: "5AC8FA"))
                            .padding(.horizontal, 3)
                            .padding(.vertical, 1)
                            .background(Color(hex: "5AC8FA").opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    if hasNote {
                        Circle()
                            .fill(isPayday ? Color(hex: "FFD60A").opacity(0.8) : isWork ? workColor.opacity(0.8) : Color(hex: "0a84ff"))
                            .frame(width: 4, height: 4)
                    }
                }
            }
            .frame(height: cellHeight)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(day == nil)
        .onAppear {
            if isToday { isPulsing = true }
        }
    }

    var backgroundColor: Color {
        guard day != nil else { return .clear }
        if isHoliday { return Color(hex: "ff3b30").opacity(0.2) }
        if isPayday && isWork { return Color(hex: "FFD60A").opacity(0.2) }
        if isPayday { return Color(hex: "FFD60A").opacity(0.15) }
        if isBankHoliday { return Color(hex: "5AC8FA").opacity(0.15) }
        if isWork { return workColor.opacity(isToday ? 0.3 : 0.18) }
        if isToday { return Color(hex: "0a84ff") }
        if hasNote { return isLightMode ? Color.black.opacity(0.06) : Color.white.opacity(0.1) }
        return isLightMode ? Color.black.opacity(0.04) : Color.white.opacity(0.04)
    }

    var borderColor: Color {
        guard day != nil else { return .clear }
        if isHoliday { return Color(hex: "ff3b30").opacity(0.5) }
        if isPayday { return Color(hex: "FFD60A").opacity(0.5) }
        if isBankHoliday { return Color(hex: "5AC8FA").opacity(0.4) }
        if isToday && isWork { return workColor }
        if isToday { return Color(hex: "0a84ff") }
        if isWork { return workColor.opacity(0.4) }
        return Color.clear
    }

    var textColor: Color {
        guard day != nil else { return .clear }
        if isHoliday { return Color(hex: "ff3b30") }
        if isPayday { return Color(hex: "FFD60A") }
        if isBankHoliday { return Color(hex: "5AC8FA") }
        if isWork { return isToday ? .white : workColor }
        if isToday { return .white }
        return isLightMode ? Color.black.opacity(0.75) : Color.white.opacity(0.85)
    }
}



// MARK: - Note Sheet
struct NoteSheet: View {
    let date: Date
    @ObservedObject var store: CalendarStore
    @ObservedObject var theme: AppTheme
    @Environment(\.dismiss) var dismiss
    @State private var text: String = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack {
            theme.bgCard.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                // Date header
                VStack(alignment: .leading, spacing: 2) {
                    Text(date.formatted(.dateTime.month(.wide).year()))
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                    Text(date.formatted(.dateTime.weekday(.wide).day()))
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                }
                .padding(.top, 8)

                // Holiday quick button
                Button(action: { text = "🏖️ Holiday" }) {
                    HStack(spacing: 6) {
                        Text("🏖️")
                            .font(.system(size: 14))
                        Text("Holiday")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color(hex: "ff3b30"))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(hex: "ff3b30").opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "ff3b30").opacity(0.3), lineWidth: 1))
                }

                // Note input — using TextField with axis: .vertical (most reliable)
                TextField("Add a note for this day…", text: $text, axis: .vertical)
                    .focused($isFocused)
                    .font(.system(size: 16))
                    .foregroundColor(theme.textPrimary)
                    .lineLimit(5...10)
                    .padding(14)
                    .background(theme.buttonBg)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(isFocused ? Color(hex: "0a84ff").opacity(0.5) : theme.border, lineWidth: 1))


                // Action buttons
                HStack(spacing: 10) {
                    if !store.note(for: date).isEmpty {
                        Button("Delete") {
                            store.save(text: "", for: date)
                            dismiss()
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Color(hex: "ff3b30"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color(hex: "ff3b30").opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: "ff3b30").opacity(0.3), lineWidth: 1))
                    }

                    Button("Cancel") { dismiss() }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.7))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.12), lineWidth: 1))

                    Button("Save") {
                        store.save(text: text, for: date)
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(LinearGradient(colors: [Color(hex: "0a84ff"), Color(hex: "5e5ce6")], startPoint: .leading, endPoint: .trailing))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(20)
        }
        .onAppear {
            text = store.note(for: date)
        }
    }
}

// MARK: - Legend Item
struct LegendItem: View {
    let color: Color
    let label: String
    var textColor: Color = .white.opacity(0.4)
    var body: some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(width: 12, height: 12)
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(textColor)
        }
    }
}

// MARK: - Note Row
struct NoteRow: View {
    let date: Date
    let text: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(date.formatted(.dateTime.day()))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .background(LinearGradient(colors: [Color(hex: "0a84ff"), Color(hex: "5e5ce6")], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Text(date.formatted(.dateTime.weekday(.wide)))
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                Text(text)
                    .font(.system(size: 14))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.primary.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Settings Sheet
struct SettingsSheet: View {
    @ObservedObject var theme: AppTheme
    @Environment(\.dismiss) var dismiss

    let colorOptions: [(name: String, hex: String)] = [
        ("Green", "34c759"),
        ("Blue", "0a84ff"),
        ("Purple", "bf5af2"),
        ("Orange", "ff9f0a"),
        ("Pink", "ff375f"),
        ("Teal", "5ac8fa"),
        ("Yellow", "ffd60a"),
        ("Red", "ff453a"),
    ]

    var body: some View {
        ZStack {
            theme.bgCard.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 24) {
                Text("Settings")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(theme.textPrimary)
                    .padding(.top, 8)

                // Light / Dark toggle
                VStack(alignment: .leading, spacing: 10) {
                    Text("APPEARANCE")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.8)
                        .foregroundColor(theme.textMuted)

                    HStack {
                        Image(systemName: theme.isLightMode ? "sun.max.fill" : "moon.fill")
                            .foregroundColor(theme.isLightMode ? Color(hex: "ffd60a") : Color(hex: "5e5ce6"))
                            .font(.system(size: 16))
                        Text(theme.isLightMode ? "Light Mode" : "Dark Mode")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(theme.textPrimary)
                        Spacer()
                        Toggle("", isOn: $theme.isLightMode)
                            .labelsHidden()
                            .tint(Color(hex: "0a84ff"))
                    }
                    .padding(14)
                    .background(theme.buttonBg)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
                }

                // Font size
                VStack(alignment: .leading, spacing: 10) {
                    Text("CALENDAR NUMBER SIZE")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.8)
                        .foregroundColor(theme.textMuted)

                    VStack(spacing: 8) {
                        HStack {
                            Text("A")
                                .font(.system(size: 12))
                                .foregroundColor(theme.textSecondary)
                            Slider(value: $theme.fontSize, in: 12...22, step: 1)
                                .tint(Color(hex: "0a84ff"))
                            Text("A")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(theme.textSecondary)
                        }
                        Text("Preview: \(Int(theme.fontSize))pt")
                            .font(.system(size: theme.fontSize, weight: .semibold))
                            .foregroundColor(theme.workColor)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .padding(14)
                    .background(theme.buttonBg)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
                }

                // Cell size
                VStack(alignment: .leading, spacing: 10) {
                    Text("DAY CELL SIZE")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.8)
                        .foregroundColor(theme.textMuted)

                    VStack(spacing: 12) {
                        // Live preview cell
                        HStack(spacing: 8) {
                            ForEach([("14", false, false), ("15", true, false), ("16", false, false), ("17", false, true), ("18", false, false)], id: \.0) { day, isWork, isToday in
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(isWork ? theme.workColor.opacity(0.18) :
                                              isToday ? Color(hex: "0a84ff") :
                                              theme.bgCell)
                                        .overlay(RoundedRectangle(cornerRadius: 8)
                                            .stroke(isWork ? theme.workColor.opacity(0.4) :
                                                    isToday ? Color(hex: "0a84ff") :
                                                    theme.border, lineWidth: 1.5))
                                    Text(day)
                                        .font(.system(size: theme.fontSize, weight: isWork || isToday ? .bold : .regular))
                                        .foregroundColor(isWork ? theme.workColor :
                                                         isToday ? .white :
                                                         theme.textPrimary)
                                }
                                .frame(height: 44.0 * theme.cellSize)
                                .frame(maxWidth: .infinity)
                            }
                        }

                        HStack {
                            Image(systemName: "square")
                                .font(.system(size: 12))
                                .foregroundColor(theme.textSecondary)
                            Slider(value: $theme.cellSize, in: 0.7...1.4, step: 0.1)
                                .tint(Color(hex: "0a84ff"))
                            Image(systemName: "square.fill")
                                .font(.system(size: 20))
                                .foregroundColor(theme.textSecondary)
                        }
                        Text(theme.cellSize == 1.0 ? "Default size" : theme.cellSize < 1.0 ? "Compact" : "Large")
                            .font(.system(size: 13))
                            .foregroundColor(theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .padding(14)
                    .background(theme.buttonBg)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
                }

                // Work day colour picker
                VStack(alignment: .leading, spacing: 10) {
                    Text("WORK DAY COLOUR")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.8)
                        .foregroundColor(theme.textMuted)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                        ForEach(colorOptions, id: \.hex) { option in
                            Button(action: { theme.workColorHex = option.hex }) {
                                VStack(spacing: 6) {
                                    ZStack {
                                        Circle()
                                            .fill(Color(hex: option.hex))
                                            .frame(width: 44, height: 44)
                                        if theme.workColorHex == option.hex {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundColor(.white)
                                        }
                                    }
                                    Text(option.name)
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.textSecondary)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(theme.buttonBg)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
                }

                Spacer()

                // Shows whether the home-screen widgets can see the app's notes and settings.
                HStack(spacing: 8) {
                    Image(systemName: SharedStore.isShared ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundColor(SharedStore.isShared ? Color(hex: "34c759") : Color(hex: "ff9f0a"))
                    Text(SharedStore.isShared ? "Widgets connected · \(SharedStore.groupID)" : "Widgets can't see your data (no App Group).")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)

                Button("Done") { dismiss() }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(LinearGradient(colors: [Color(hex: "0a84ff"), Color(hex: "5e5ce6")], startPoint: .leading, endPoint: .trailing))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(20)
        }
    }
}

#Preview {
    ContentView()
}

