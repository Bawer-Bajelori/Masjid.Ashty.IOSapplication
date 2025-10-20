import Foundation

extension API {
    enum Types {

        enum Response {

            // MARK: - PrayerTimes (unchanged)
            struct PrayerTimes: Decodable {
                var data: Data
                struct Data: Decodable {
                    var timings: Timings
                }
                struct Timings: Decodable {
                    var Fajr: String
                    var Sunrise: String
                    var Dhuhr: String
                    var Asr: String
                    var Maghrib: String
                    var Isha: String
                }
            }

            // MARK: - CalendarTimes (FIXED: now includes 'date')
            struct CalendarTimes: Decodable {
                var data: [DayData]

                struct DayData: Decodable {
                    var timings: Timings
                    var date: DateInfo
                }

                struct Timings: Decodable {
                    var Fajr: String
                    var Sunrise: String
                    var Dhuhr: String
                    var Asr: String
                    var Maghrib: String
                    var Isha: String
                }

                struct DateInfo: Decodable {
                    var gregorian: Gregorian
                    var hijri: Hijri
                }

                struct Gregorian: Decodable {
                    var day: String
                    var weekday: Weekday
                    var month: Month
                    var year: String
                }

                struct Hijri: Decodable {
                    var day: String
                    var weekday: Weekday?
                    var month: Month
                    var year: String
                }

                struct Month: Decodable {
                    var number: Int
                    var en: String
                }

                struct Weekday: Decodable {
                    var en: String
                }
            }

            // MARK: - HijriCalendarTimes (FIXED: now includes 'date')
            struct HijriCalendarTimes: Decodable {
                var data: [DayData]

                struct DayData: Decodable {
                    var timings: Timings
                    var date: DateInfo
                }

                struct Timings: Decodable {
                    var Fajr: String
                    var Sunrise: String
                    var Dhuhr: String
                    var Asr: String
                    var Maghrib: String
                    var Isha: String
                }

                struct DateInfo: Decodable {
                    var gregorian: Gregorian
                    var hijri: Hijri
                }

                struct Gregorian: Decodable {
                    var day: String
                    var weekday: Weekday
                    var month: Month
                    var year: String
                }

                struct Hijri: Decodable {
                    var day: String
                    var weekday: Weekday?
                    var month: Month
                    var year: String
                }

                struct Month: Decodable {
                    var number: Int
                    var en: String
                }

                struct Weekday: Decodable {
                    var en: String
                }
            }
        }

        enum Request {
            struct Empty: Encodable {}
        }

        enum Error: LocalizedError {
            case generic(reason: String)
            case `internal`(reason: String)
            var errorDescription: String? {
                switch self {
                case .generic(let reason):   return reason
                case .internal(let reason):  return "internal error: \(reason)"
                }
            }
        }

        enum EndPoint {
            case prayerTime(
                city: String,
                state: String,
                country: String,
                method: String,
                iso8601: String
            )
            case calendarTime(
                city: String,
                state: String,
                country: String,
                method: String,
                iso8601: String,
                year: String,
                month: String
            )
            case hijriCalendarTime(
                city: String,
                state: String,
                country: String,
                method: String,
                iso8601: String,
                year: String,
                month: String
            )

            var url: URL {
                var components = URLComponents()
                components.scheme = "https"
                components.host   = "api.aladhan.com"

                switch self {
                case .prayerTime(let city, let state, let country, let method, let iso8601):
                    components.path = "/v1/timingsByCity"
                    components.queryItems = [
                        URLQueryItem(name: "city", value: city),
                        URLQueryItem(name: "state", value: state),
                        URLQueryItem(name: "country", value: country),
                        URLQueryItem(name: "method", value: method),
                        URLQueryItem(name: "iso8601", value: iso8601)
                    ]

                case .calendarTime(let city, let state, let country, let method, let iso8601, let year, let month):
                    components.path = "/v1/calendarByCity"
                    components.queryItems = [
                        URLQueryItem(name: "city", value: city),
                        URLQueryItem(name: "state", value: state),
                        URLQueryItem(name: "country", value: country),
                        URLQueryItem(name: "method", value: method),
                        URLQueryItem(name: "iso8601", value: iso8601),
                        URLQueryItem(name: "year", value: year),
                        URLQueryItem(name: "month", value: month)
                    ]

                case .hijriCalendarTime(let city, let state, let country, let method, let iso8601, let year, let month):
                    components.path = "/v1/hijriCalendarByCity"
                    components.queryItems = [
                        URLQueryItem(name: "city", value: city),
                        URLQueryItem(name: "state", value: state),
                        URLQueryItem(name: "country", value: country),
                        URLQueryItem(name: "method", value: method),
                        URLQueryItem(name: "iso8601", value: iso8601),
                        URLQueryItem(name: "year", value: year),
                        URLQueryItem(name: "month", value: month)
                    ]
                }

                guard let url = components.url else {
                    fatalError("Invalid URL components for \(self)")
                }
                return url
            }
        }

        enum Method: String {
            case get
            case post
        }
    }
}
