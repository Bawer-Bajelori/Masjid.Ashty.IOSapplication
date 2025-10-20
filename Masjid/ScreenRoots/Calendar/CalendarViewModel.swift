import SwiftUI
import Foundation
import Combine

// MARK: - View Models & Types

struct Month {
    var name: String
    var number: Int
}

struct CalendarPrayerTime {
    var name: String
    var prayerTime: String
}

struct Day: Identifiable {
    var id = UUID()
    var weekDayCellText: String
    var prayerTimes: [CalendarPrayerTime]
    var month: Month
    var year: String
    var currentDayIndex: Int?
}

enum CalendarType {
    case gregorian
    case hijri
}

struct CalendarKey: Hashable {
    var month: Int
    var year: Int
    var type: CalendarType
}

struct CalendarViewState {
    var days: [Day] = []
    var loadingState: LoadingState = .loading
    var errorMessage: String = "Error\nCheck Network Connection"
    var errorButtonMessage: String = "Try Again"
    var type: CalendarType = .gregorian
    var calendarTitle: String = ""

    enum LoadingState: Equatable {
        case success
        case error(errorMessage: String)
        case loading
    }

    var buttonText: String {
        switch type {
        case .gregorian: return "Hijri"
        case .hijri:     return "Gregorian"
        }
    }
}

final class CalenderViewModel: ObservableObject {
    @Published var state: CalendarViewState

    // MARK: Today helpers (auto-updating timezone)
    private var cal: Calendar { .autoupdatingCurrent }
    private var todayMonth: Int { cal.component(.month, from: Date()) }
    private var todayYear: Int { cal.component(.year, from: Date()) }
    private var todayDayIndex: Int { cal.component(.day, from: Date()) - 1 }

    // Hijri helpers captured from the Gregorian “today” row
    private(set) var currentHijriMonth: Int?
    private(set) var currentHijriYear: Int?
    private var currentHijriDayIndex: Int = 0

    // Remember last visited month/year per calendar type
    var rememberMonth: Int?
    var rememberYear: Int?
    var rememberHijriMonth: Int?
    var rememberHijriYear: Int?

    private var currentCalendarKey: CalendarKey
    private var calendarMap: [CalendarKey: [Day]] = [:]

    init() {
        self.state = CalendarViewState()

        // Avoid using self/computed props before init completes
        let initCal = Calendar.autoupdatingCurrent
        let tMonth = initCal.component(.month, from: Date())
        let tYear  = initCal.component(.year, from: Date())

        self.currentCalendarKey = CalendarKey(month: tMonth, year: tYear, type: .gregorian)
        fetchCalendarData()
    }

    // MARK: - UI Actions

    func errorButtonOnClick() {
        switch state.type {
        case .gregorian: fetchCalendarData()
        case .hijri:     fetchHijriCalendarData()
        }
    }

    func calendarTypeButtonOnClick() {
        switch state.type {
        case .gregorian:
            if let hm = currentHijriMonth, let hy = currentHijriYear {
                currentCalendarKey = CalendarKey(
                    month: rememberHijriMonth ?? hm,
                    year:  rememberHijriYear ?? hy,
                    type:  .hijri
                )
                getData(for: .hijri)
            }
        case .hijri:
            currentCalendarKey = CalendarKey(
                month: rememberMonth ?? todayMonth,
                year:  rememberYear  ?? todayYear,
                type:  .gregorian
            )
            getData(for: .gregorian)
        }
    }

    func nextButtonOnClick() {
        currentCalendarKey = CalendarKey(
            month: (currentCalendarKey.month == 12) ? 1 : currentCalendarKey.month + 1,
            year:  currentCalendarKey.year + ((currentCalendarKey.month == 12) ? 1 : 0),
            type:  currentCalendarKey.type
        )
        rememberMonthOn()
        getData(for: currentCalendarKey.type)
    }

    func previousButtonOnClick() {
        currentCalendarKey = CalendarKey(
            month: (currentCalendarKey.month == 1) ? 12 : currentCalendarKey.month - 1,
            year:  currentCalendarKey.year - ((currentCalendarKey.month == 1) ? 1 : 0),
            type:  currentCalendarKey.type
        )
        rememberMonthOn()
        getData(for: currentCalendarKey.type)
    }

    private func rememberMonthOn() {
        switch state.type {
        case .gregorian:
            rememberMonth = currentCalendarKey.month
            rememberYear  = currentCalendarKey.year
        case .hijri:
            rememberHijriMonth = currentCalendarKey.month
            rememberHijriYear  = currentCalendarKey.year
        }
    }

    private func getData(for calendarType: CalendarType) {
        if let cached = calendarMap[currentCalendarKey] {
            state.days = cached
            state.calendarTitle = "\(cached.first?.month.name ?? "") \(cached.first?.year ?? "")"
            state.type = currentCalendarKey.type
            state.loadingState = .success
            return
        }
        switch calendarType {
        case .gregorian: fetchCalendarData()
        case .hijri:     fetchHijriCalendarData()
        }
    }

    // MARK: - Networking

    func fetchCalendarData() {
        state.loadingState = .loading
        API.Client.shared.get(.calendarTime(
            city: "El Cajon",
            state: "California",
            country: "US",
            method: "2",
            iso8601: "false",
            year: String(currentCalendarKey.year),
            month: String(currentCalendarKey.month)
        )) { [weak self] (result: Result<API.Types.Response.CalendarTimes, API.Types.Error>) in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let success):
                    let days = self.mapResponseToDays(success)
                    self.calendarMap[self.currentCalendarKey] = days
                    self.state.days = days
                    self.state.type = .gregorian
                    self.state.calendarTitle = "\(days.first?.month.name ?? "") \(days.first?.year ?? "")"
                    self.state.loadingState = .success

                    // Capture Hijri today mapping like Kotlin code
                    let tMonth = self.todayMonth
                    let tYear  = self.todayYear
                    let tIndex = self.todayDayIndex
                    if success.data.indices.contains(tIndex) {
                        let g = success.data[tIndex].date.gregorian
                        if g.month.number == tMonth, Int(g.year) == tYear {
                            let h = success.data[tIndex].date.hijri
                            self.currentHijriMonth = h.month.number
                            self.currentHijriYear  = Int(h.year)
                            self.currentHijriDayIndex = (Int(h.day) ?? 1) - 1
                        }
                    }

                case .failure(let err):
                    self.state.loadingState = .error(errorMessage: err.errorDescription ?? "Unknown error")
                }
            }
        }
    }

    func fetchHijriCalendarData() {
        state.loadingState = .loading
        API.Client.shared.get(.hijriCalendarTime(
            city: "El Cajon",
            state: "California",
            country: "US",
            method: "2",
            iso8601: "false",
            year: String(currentCalendarKey.year),
            month: String(currentCalendarKey.month)
        )) { [weak self] (result: Result<API.Types.Response.HijriCalendarTimes, API.Types.Error>) in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let success):
                    let days = self.hijriMapResponseToDays(success)
                    self.calendarMap[self.currentCalendarKey] = days
                    self.state.days = days
                    self.state.type = .hijri
                    self.state.calendarTitle = "\(days.first?.month.name ?? "") \(days.first?.year ?? "")"
                    self.state.loadingState = .success

                case .failure(let err):
                    self.state.loadingState = .error(errorMessage: err.errorDescription ?? "Unknown error")
                }
            }
        }
    }

    // MARK: - Mapping (now formats times as 12-hour AM/PM)

    private func mapResponseToDays(_ response: API.Types.Response.CalendarTimes) -> [Day] {
        let tMonth = todayMonth
        let tYear  = todayYear
        let tIndex = todayDayIndex

        return response.data.map { item in
            let g = item.date.gregorian
            let times = item.timings
            return Day(
                weekDayCellText: "\(g.day)\n\(String(g.weekday.en.prefix(3)))",
                prayerTimes: [
                    CalendarPrayerTime(name: "Fajr",    prayerTime: formatCalendarAthan(times.Fajr)),
                    CalendarPrayerTime(name: "Sunrise", prayerTime: formatCalendarAthan(times.Sunrise)),
                    CalendarPrayerTime(name: "Dhuhr",   prayerTime: formatCalendarAthan(times.Dhuhr)),
                    CalendarPrayerTime(name: "Asr",     prayerTime: formatCalendarAthan(times.Asr)),
                    CalendarPrayerTime(name: "Maghrib", prayerTime: formatCalendarAthan(times.Maghrib)),
                    CalendarPrayerTime(name: "Isha",    prayerTime: formatCalendarAthan(times.Isha))
                ],
                month: Month(name: g.month.en, number: g.month.number),
                year: g.year,
                currentDayIndex: (g.month.number == tMonth && Int(g.year) == tYear) ? tIndex : nil
            )
        }
    }

    private func hijriMapResponseToDays(_ response: API.Types.Response.HijriCalendarTimes) -> [Day] {
        let tMonth = todayMonth
        let tYear  = todayYear
        let tHijriIndex = currentHijriDayIndex

        return response.data.map { item in
            let h = item.date.hijri
            let g = item.date.gregorian
            let times = item.timings
            return Day(
                weekDayCellText: "\(h.day)\n\(String(g.weekday.en.prefix(3)))",
                prayerTimes: [
                    CalendarPrayerTime(name: "Fajr",    prayerTime: formatCalendarAthan(times.Fajr)),
                    CalendarPrayerTime(name: "Sunrise", prayerTime: formatCalendarAthan(times.Sunrise)),
                    CalendarPrayerTime(name: "Dhuhr",   prayerTime: formatCalendarAthan(times.Dhuhr)),
                    CalendarPrayerTime(name: "Asr",     prayerTime: formatCalendarAthan(times.Asr)),
                    CalendarPrayerTime(name: "Maghrib", prayerTime: formatCalendarAthan(times.Maghrib)),
                    CalendarPrayerTime(name: "Isha",    prayerTime: formatCalendarAthan(times.Isha))
                ],
                month: Month(name: h.month.en, number: h.month.number),
                year: h.year,
                currentDayIndex: (g.month.number == tMonth && Int(g.year) == tYear) ? tHijriIndex : nil
            )
        }
    }

    /// Converts "HH:mm" (optionally followed by " (TZ)") into "h:mm a". Falls back to raw if parsing fails.
    private func formatCalendarAthan(_ raw: String) -> String {
        // 1) Strip trailing timezone text like " (PDT)"
        let stripped: String = {
            if let range = raw.range(of: " (") {
                return String(raw[..<range.lowerBound])
            }
            return raw
        }()

        // 2) Extract the first HH:mm pattern (Aladhan returns "HH:mm")
        //    This is defensive in case of any extra text.
        let hhmm: String = {
            let pattern = #"([01]\d|2[0-3]):[0-5]\d"#
            if let r = stripped.range(of: pattern, options: .regularExpression) {
                return String(stripped[r])
            }
            return stripped
        }()

        // 3) Convert to 12-hour using your TimeUtils
        if let twelve = TimeUtils.convertTo12HourFormat(hhmm) {
            return twelve
        }
        return stripped
    }
}
