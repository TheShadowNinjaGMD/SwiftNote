//
//  CalendarPicker.swift
//  SwiftNote — a month-grid date picker and a compact date-and-time field that opens it.
//  Used by the Calendar event sheet and the Reminder sheet.
//

import SwiftUI

// MARK: - Calendar maths (no UI, so it is easy to check)
enum MonthGrid {
    static func startOfMonth(_ date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    /// One entry per grid cell: `nil` for the blanks before the 1st, then each day of the month.
    static func cells(for month: Date, calendar: Calendar = .current) -> [Date?] {
        let first = startOfMonth(month, calendar: calendar)
        guard let days = calendar.range(of: .day, in: .month, for: first) else { return [] }
        let weekday = calendar.component(.weekday, from: first)
        let blanks = (weekday - calendar.firstWeekday + 7) % 7
        var out: [Date?] = Array(repeating: nil, count: blanks)
        for day in days {
            out.append(calendar.date(byAdding: .day, value: day - 1, to: first))
        }
        return out
    }

    /// Single-letter weekday names, starting on the user's first weekday.
    static func weekdayHeaders(calendar: Calendar = .current) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let shift = calendar.firstWeekday - 1
        return Array(symbols[shift...]) + Array(symbols[..<shift])
    }

    /// The day from `day` with the time of day from `time`.
    static func merge(day: Date, time: Date, calendar: Calendar = .current) -> Date {
        var parts = calendar.dateComponents([.year, .month, .day], from: day)
        let clock = calendar.dateComponents([.hour, .minute], from: time)
        parts.hour = clock.hour
        parts.minute = clock.minute
        return calendar.date(from: parts) ?? day
    }
}

// MARK: - Month grid
struct CalendarGrid: View {
    @Binding var selection: Date
    var minimum: Date? = nil

    @ObservedObject private var settings = AppSettings.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var month: Date
    @State private var hovered: Date?
    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    init(selection: Binding<Date>, minimum: Date? = nil) {
        _selection = selection
        self.minimum = minimum
        _month = State(initialValue: MonthGrid.startOfMonth(selection.wrappedValue))
    }

    var body: some View {
        VStack(spacing: 8) {
            header
            HStack(spacing: 2) {
                ForEach(Array(MonthGrid.weekdayHeaders().enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(MonthGrid.cells(for: month).enumerated()), id: \.offset) { _, day in
                    if let day { dayCell(day) } else { Color.clear.frame(height: 30) }
                }
            }
            .id(month)
            .transition(.opacity)
        }
        .focusable()
        .onKeyPress(.leftArrow) { move(days: -1) }
        .onKeyPress(.rightArrow) { move(days: 1) }
        .onKeyPress(.upArrow) { move(days: -7) }
        .onKeyPress(.downArrow) { move(days: 7) }
        .onChange(of: selection) { _, new in
            if !calendar.isDate(new, equalTo: month, toGranularity: .month) {
                setMonth(MonthGrid.startOfMonth(new))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Text(month, format: .dateTime.month(.wide).year())
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                .help("Previous month")
                .accessibilityLabel("Previous month")
            Button("Today") { setMonth(MonthGrid.startOfMonth(Date())) }
                .help("Jump to this month")
            Button { shift(1) } label: { Image(systemName: "chevron.right") }
                .help("Next month")
                .accessibilityLabel("Next month")
        }
        .buttonStyle(.borderless)
        .font(.system(size: 11, weight: .medium))
    }

    private func dayCell(_ day: Date) -> some View {
        let selected = calendar.isDate(day, inSameDayAs: selection)
        let isToday = calendar.isDateInToday(day)
        let blocked = isBeforeMinimum(day)
        let accent = settings.accentColor
        return Button { pick(day) } label: {
            Text("\(calendar.component(.day, from: day))")
                .font(.system(size: 12, weight: selected ? .semibold : .regular).monospacedDigit())
                .foregroundStyle(selected ? Color.white : (blocked ? Color.secondary.opacity(0.4) : Color.primary))
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(
                    Circle()
                        .fill(selected ? accent : (hovered == day && !blocked ? Color.primary.opacity(0.08) : Color.clear))
                        .frame(width: 28, height: 28)
                )
                .overlay(
                    Circle()
                        .strokeBorder(accent.opacity(isToday && !selected ? 0.8 : 0), lineWidth: 1.5)
                        .frame(width: 28, height: 28)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(DayPressStyle())
        .disabled(blocked)
        .onHover { inside in
            if inside { hovered = day } else if hovered == day { hovered = nil }
        }
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Actions
    private func isBeforeMinimum(_ day: Date) -> Bool {
        guard let minimum else { return false }
        return day < calendar.startOfDay(for: minimum)
    }

    private func pick(_ day: Date) {
        var next = MonthGrid.merge(day: day, time: selection)
        if let minimum, next < minimum { next = minimum }
        selection = next
    }

    private func move(days: Int) -> KeyPress.Result {
        guard let next = calendar.date(byAdding: .day, value: days, to: selection) else { return .ignored }
        if isBeforeMinimum(next) { return .handled }
        selection = next
        return .handled
    }

    private func shift(_ months: Int) {
        guard let next = calendar.date(byAdding: .month, value: months, to: month) else { return }
        setMonth(next)
    }

    private func setMonth(_ target: Date) {
        if settings.animationsEnabled && !reduceMotion {
            withAnimation(.easeOut(duration: 0.16)) { month = target }
        } else {
            month = target
        }
    }
}

/// Day buttons react on press, not on release.
private struct DayPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Date and time field
struct DateTimeField: View {
    @Binding var date: Date
    var minimum: Date? = nil
    var showsTime: Bool = true

    @ObservedObject private var settings = AppSettings.shared
    @State private var open = false

    var body: some View {
        Button { open.toggle() } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar").foregroundStyle(settings.accentColor)
                Text(summary).monospacedDigit().lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9)).foregroundStyle(.secondary)
            }
            .font(.system(size: 12))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(summary)
        .accessibilityHint("Opens a calendar")
        .popover(isPresented: $open, arrowEdge: .bottom) { picker }
    }

    private var summary: String {
        let calendar = Calendar.current
        let day: String
        if calendar.isDateInToday(date) {
            day = "Today"
        } else if calendar.isDateInTomorrow(date) {
            day = "Tomorrow"
        } else if calendar.isDate(date, equalTo: Date(), toGranularity: .year) {
            day = date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        } else {
            day = date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
        }
        return showsTime ? day + ", " + date.formatted(date: .omitted, time: .shortened) : day
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                quickButton("Today", offset: 0)
                quickButton("Tomorrow", offset: 1)
                quickButton("Next week", offset: 7)
            }
            CalendarGrid(selection: $date, minimum: minimum)
            if showsTime {
                Divider()
                HStack {
                    Text("Time").font(.system(size: 12))
                    Spacer()
                    timePicker
                }
            }
            HStack {
                Spacer()
                Button("Done") { open = false }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 268)
    }

    @ViewBuilder private var timePicker: some View {
        if let minimum {
            DatePicker("", selection: $date, in: minimum..., displayedComponents: .hourAndMinute).labelsHidden()
        } else {
            DatePicker("", selection: $date, displayedComponents: .hourAndMinute).labelsHidden()
        }
    }

    private func quickButton(_ title: String, offset: Int) -> some View {
        Button(title) {
            let calendar = Calendar.current
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: Date())) else { return }
            var next = MonthGrid.merge(day: day, time: date)
            if let minimum, next < minimum { next = minimum }
            date = next
        }
        .buttonStyle(SoftButtonStyle(tint: settings.accentColor))
    }
}
