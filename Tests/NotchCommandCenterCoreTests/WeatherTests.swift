import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Weather")
struct WeatherTests {
    @Test("maps WMO weather codes to symbols and descriptions")
    func mapsWMOWeatherCodesToSymbolsAndDescriptions() {
        #expect(WeatherCodeDescription.describe(0, language: .english).systemImage == "sun.max.fill")
        #expect(WeatherCodeDescription.describe(0, language: .english).text == "Clear")
        #expect(WeatherCodeDescription.describe(61, language: .english).systemImage == "cloud.rain.fill")
        #expect(WeatherCodeDescription.describe(61, language: .english).text == "Rain")
        #expect(WeatherCodeDescription.describe(61, language: .simplifiedChinese).text == "雨")
        #expect(WeatherCodeDescription.describe(999, language: .english).systemImage == "cloud.fill")
    }

    @Test("snapshot exposes six hour forecast payloads")
    func snapshotExposesSixHourForecastPayloads() {
        let now = Date(timeIntervalSince1970: 10)
        let snapshot = WeatherSnapshot(
            temperature: 21.4,
            apparentTemperature: 20.8,
            weatherCode: 0,
            hourly: (0..<6).map { index in
                HourlyForecast(time: now.addingTimeInterval(Double(index) * 3600), temperature: Double(index), weatherCode: index)
            },
            fetchedAt: now
        )

        #expect(snapshot.hourly.count == 6)
        #expect(snapshot.description.systemImage == "sun.max.fill")
    }

    @Test("Met Norway fallback payload converts timeseries to weather snapshot")
    func metNorwayFallbackPayloadConvertsTimeseriesToWeatherSnapshot() throws {
        let payload = """
        {
          "properties": {
            "timeseries": [
              {
                "time": "2026-07-04T15:00:00Z",
                "data": {
                  "instant": { "details": { "air_temperature": 26.6 } },
                  "next_1_hours": { "summary": { "symbol_code": "lightrain" } }
                }
              },
              {
                "time": "2026-07-04T16:00:00Z",
                "data": {
                  "instant": { "details": { "air_temperature": 26.7 } },
                  "next_1_hours": { "summary": { "symbol_code": "rain" } }
                }
              },
              {
                "time": "2026-07-04T17:00:00Z",
                "data": {
                  "instant": { "details": { "air_temperature": 27.1 } },
                  "next_1_hours": { "summary": { "symbol_code": "clearsky_day" } }
                }
              }
            ]
          }
        }
        """
        let data = try #require(payload.data(using: .utf8))
        let fetchedAt = Date(timeIntervalSince1970: 42)

        let snapshot = try WeatherPayloadDecoder.decodeMetNoLocationForecast(data, now: fetchedAt)

        #expect(snapshot.temperature == 26.6)
        #expect(snapshot.apparentTemperature == 26.6)
        #expect(snapshot.weatherCode == 61)
        #expect(snapshot.hourly.count == 3)
        #expect(snapshot.hourly[1].temperature == 26.7)
        #expect(snapshot.hourly[1].weatherCode == 63)
        #expect(snapshot.hourly[2].weatherCode == 0)
        #expect(snapshot.fetchedAt == fetchedAt)
    }

    @Test("weather request plan tries Met Norway after Open Meteo")
    func weatherRequestPlanTriesMetNorwayAfterOpenMeteo() throws {
        let endpoints = WeatherRequestPlan.endpoints(latitude: 31.2304, longitude: 121.4737)

        #expect(endpoints.count == 2)
        #expect(endpoints.map(\.kind) == [.openMeteo, .metNorway])
        #expect(endpoints[0].timeout < endpoints[1].timeout)
        #expect(endpoints[0].url.host() == "api.open-meteo.com")
        #expect(endpoints[1].url.host() == "api.met.no")
        #expect(endpoints[1].headers["User-Agent"]?.contains("Eave") == true)
    }

    @Test("snapshot marks forecasts stale after cache duration")
    func snapshotMarksForecastsStaleAfterCacheDuration() {
        let fetchedAt = Date(timeIntervalSince1970: 1_000)
        let snapshot = WeatherSnapshot(
            temperature: 21.4,
            apparentTemperature: 20.8,
            weatherCode: 0,
            hourly: [],
            fetchedAt: fetchedAt
        )

        #expect(snapshot.isStale(asOf: fetchedAt.addingTimeInterval(899), cacheDuration: 900) == false)
        #expect(snapshot.isStale(asOf: fetchedAt.addingTimeInterval(901), cacheDuration: 900))
    }

    @Test("location authorization policy accepts when-in-use access")
    func locationAuthorizationPolicyAcceptsWhenInUseAccess() {
        #expect(WeatherLocationAuthorizationPolicy.decision(for: .notDetermined) == .requestAuthorizationAndLocation)
        #expect(WeatherLocationAuthorizationPolicy.decision(for: .authorizedWhenInUse) == .requestLocation)
        #expect(WeatherLocationAuthorizationPolicy.decision(for: .authorizedAlways) == .requestLocation)
        #expect(WeatherLocationAuthorizationPolicy.decision(for: .denied) == .permissionDenied)
        #expect(WeatherLocationAuthorizationPolicy.decision(for: .restricted) == .permissionDenied)
        #expect(WeatherLocationAuthorizationPolicy.decision(for: .unavailable) == .unavailable)
    }

    @Test("weather empty state distinguishes authorized refresh from location denial")
    func weatherEmptyStateDistinguishesAuthorizedRefreshFromLocationDenial() {
        #expect(
            WeatherEmptyStateMessage.text(
                authorization: .authorizedAlways,
                diagnosticDetail: nil,
                language: .simplifiedChinese
            ) == "正在获取天气"
        )
        #expect(
            WeatherEmptyStateMessage.text(
                authorization: .denied,
                diagnosticDetail: nil,
                language: .simplifiedChinese
            ) == "天气不可用 - 位置已关闭"
        )
        #expect(
            WeatherEmptyStateMessage.text(
                authorization: .authorizedWhenInUse,
                diagnosticDetail: "Updated forecast",
                language: .english
            ) == "Fetching weather"
        )
    }

    @Test("weather empty state surfaces authorized refresh failures")
    func weatherEmptyStateSurfacesAuthorizedRefreshFailures() {
        let presentation = WeatherEmptyStateMessage.presentation(
            authorization: .authorizedWhenInUse,
            diagnosticStatus: .warning,
            diagnosticDetail: "The operation couldn’t be completed.",
            language: .simplifiedChinese
        )

        #expect(presentation.title == "天气暂不可用")
        #expect(presentation.detail == "稍后自动重试")
        #expect(presentation.systemImage == "cloud.slash")
    }

    @Test("today date label includes localized day suffix")
    func todayDateLabelIncludesLocalizedDaySuffix() {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = 2026
        components.month = 7
        components.day = 3
        let date = try! #require(components.date)
        let timeZone = try! #require(TimeZone(secondsFromGMT: 0))

        #expect(TodayDatePresentation.monthDayLabel(for: date, language: .simplifiedChinese, timeZone: timeZone) == "7月3日")
        #expect(TodayDatePresentation.monthDayLabel(for: date, language: .english, timeZone: timeZone) == "Jul 3")
        #expect(TodayDatePresentation.weekdayLabel(for: date, language: .simplifiedChinese, timeZone: timeZone) == "周五")
        #expect(TodayDatePresentation.weekdayLabel(for: date, language: .english, timeZone: timeZone) == "FRI")
    }

    @Test("weather empty state keeps failure text out of successful snapshots")
    func weatherEmptyStateKeepsFailureTextOutOfSuccessfulSnapshots() {
        let presentation = WeatherEmptyStateMessage.presentation(
            authorization: .authorizedWhenInUse,
            diagnosticStatus: .ok,
            diagnosticDetail: "Updated forecast",
            language: .simplifiedChinese
        )

        #expect(presentation.title == "正在获取天气")
        #expect(presentation.detail == nil)
        #expect(presentation.systemImage == "location.viewfinder")
    }

    @Test("missing authorized weather retries while Today is visible")
    func missingAuthorizedWeatherRetriesWhileTodayIsVisible() {
        #expect(
            TodayWeatherRefreshPolicy.shouldRefreshWeather(
                tick: 10,
                hasSnapshot: false,
                authorization: .authorizedWhenInUse
            )
        )
        #expect(
            TodayWeatherRefreshPolicy.shouldRefreshWeather(
                tick: 10,
                hasSnapshot: false,
                authorization: .denied
            ) == false
        )
        #expect(
            TodayWeatherRefreshPolicy.shouldRefreshWeather(
                tick: 10,
                hasSnapshot: true,
                authorization: .authorizedWhenInUse
            ) == false
        )
        #expect(
            TodayWeatherRefreshPolicy.shouldRefreshWeather(
                tick: 900,
                hasSnapshot: true,
                authorization: .authorizedWhenInUse
            )
        )
    }
}
