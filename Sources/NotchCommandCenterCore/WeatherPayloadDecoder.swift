import Foundation

public enum WeatherPayloadDecoder {
    public static func decodeMetNoLocationForecast(_ data: Data, now: Date = Date()) throws -> WeatherSnapshot {
        try JSONDecoder()
            .decode(MetNoLocationForecast.self, from: data)
            .snapshot(now: now)
    }
}

private enum WeatherPayloadDecodingError: Error {
    case emptyForecast
    case invalidForecastTime
}

private struct MetNoLocationForecast: Decodable {
    var properties: Properties

    struct Properties: Decodable {
        var timeseries: [Timeseries]
    }

    struct Timeseries: Decodable {
        var time: String
        var data: ForecastData
    }

    struct ForecastData: Decodable {
        var instant: Instant
        var next1Hours: ForecastWindow?
        var next6Hours: ForecastWindow?
        var next12Hours: ForecastWindow?

        enum CodingKeys: String, CodingKey {
            case instant
            case next1Hours = "next_1_hours"
            case next6Hours = "next_6_hours"
            case next12Hours = "next_12_hours"
        }

        var symbolCode: String? {
            next1Hours?.summary.symbolCode
                ?? next6Hours?.summary.symbolCode
                ?? next12Hours?.summary.symbolCode
        }
    }

    struct Instant: Decodable {
        var details: Details
    }

    struct Details: Decodable {
        var airTemperature: Double

        enum CodingKeys: String, CodingKey {
            case airTemperature = "air_temperature"
        }
    }

    struct ForecastWindow: Decodable {
        var summary: Summary
    }

    struct Summary: Decodable {
        var symbolCode: String

        enum CodingKeys: String, CodingKey {
            case symbolCode = "symbol_code"
        }
    }

    func snapshot(now: Date) throws -> WeatherSnapshot {
        guard let first = properties.timeseries.first else {
            throw WeatherPayloadDecodingError.emptyForecast
        }

        let forecasts = try properties.timeseries.prefix(6).map { entry in
            HourlyForecast(
                time: try Self.parseDate(entry.time),
                temperature: entry.data.instant.details.airTemperature,
                weatherCode: Self.weatherCode(for: entry.data.symbolCode)
            )
        }

        return WeatherSnapshot(
            temperature: first.data.instant.details.airTemperature,
            apparentTemperature: first.data.instant.details.airTemperature,
            weatherCode: Self.weatherCode(for: first.data.symbolCode),
            hourly: forecasts,
            fetchedAt: now
        )
    }

    private static func parseDate(_ value: String) throws -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        guard let date = formatter.date(from: value) else {
            throw WeatherPayloadDecodingError.invalidForecastTime
        }
        return date
    }

    private static func weatherCode(for symbolCode: String?) -> Int {
        let normalized = (symbolCode ?? "")
            .lowercased()
            .replacingOccurrences(of: "_day", with: "")
            .replacingOccurrences(of: "_night", with: "")
            .replacingOccurrences(of: "_polartwilight", with: "")

        if normalized.contains("clearsky") { return 0 }
        if normalized.contains("fair") || normalized.contains("partlycloudy") { return 2 }
        if normalized.contains("fog") { return 45 }
        if normalized.contains("thunder") { return 95 }
        if normalized.contains("snow") { return 71 }
        if normalized.contains("sleet") { return 67 }
        if normalized.contains("heavyrain") { return 65 }
        if normalized.contains("lightrain") { return 61 }
        if normalized.contains("rain") { return 63 }
        if normalized.contains("cloudy") { return 3 }
        return 3
    }
}
