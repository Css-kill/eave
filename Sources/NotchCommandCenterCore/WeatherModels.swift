import Foundation

public struct WeatherDescription: Codable, Equatable, Sendable {
    public var systemImage: String
    public var text: String

    public init(systemImage: String, text: String) {
        self.systemImage = systemImage
        self.text = text
    }
}

public enum WeatherCodeDescription {
    public static func describe(_ code: Int, language: ProductLanguage = .current) -> WeatherDescription {
        switch code {
        case 0:
            return WeatherDescription(systemImage: "sun.max.fill", text: ProductText.text(.weatherClear, language: language))
        case 1, 2, 3:
            return WeatherDescription(systemImage: "cloud.sun.fill", text: ProductText.text(.weatherPartlyCloudy, language: language))
        case 45, 48:
            return WeatherDescription(systemImage: "cloud.fog.fill", text: ProductText.text(.weatherFog, language: language))
        case 51, 53, 55, 56, 57:
            return WeatherDescription(systemImage: "cloud.drizzle.fill", text: ProductText.text(.weatherDrizzle, language: language))
        case 61, 63, 65, 66, 67, 80, 81, 82:
            return WeatherDescription(systemImage: "cloud.rain.fill", text: ProductText.text(.weatherRain, language: language))
        case 71, 73, 75, 77, 85, 86:
            return WeatherDescription(systemImage: "cloud.snow.fill", text: ProductText.text(.weatherSnow, language: language))
        case 95, 96, 99:
            return WeatherDescription(systemImage: "cloud.bolt.rain.fill", text: ProductText.text(.weatherThunderstorm, language: language))
        default:
            return WeatherDescription(systemImage: "cloud.fill", text: ProductText.text(.weatherGeneric, language: language))
        }
    }
}

public enum WeatherLocationAuthorization: Equatable, Sendable {
    case notDetermined
    case authorizedWhenInUse
    case authorizedAlways
    case denied
    case restricted
    case unavailable
}

public enum WeatherLocationAuthorizationDecision: Equatable, Sendable {
    case requestAuthorizationAndLocation
    case requestLocation
    case permissionDenied
    case unavailable
}

public enum WeatherLocationAuthorizationPolicy {
    public static func decision(for authorization: WeatherLocationAuthorization) -> WeatherLocationAuthorizationDecision {
        switch authorization {
        case .notDetermined:
            return .requestAuthorizationAndLocation
        case .authorizedWhenInUse, .authorizedAlways:
            return .requestLocation
        case .denied, .restricted:
            return .permissionDenied
        case .unavailable:
            return .unavailable
        }
    }
}

public struct WeatherEmptyStatePresentation: Equatable, Sendable {
    public var title: String
    public var detail: String?
    public var systemImage: String

    public init(title: String, detail: String?, systemImage: String) {
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
    }
}

public enum WeatherEmptyStateMessage {
    public static func text(
        authorization: WeatherLocationAuthorization,
        diagnosticDetail: String?,
        language: ProductLanguage = .current
    ) -> String {
        presentation(
            authorization: authorization,
            diagnosticStatus: nil,
            diagnosticDetail: diagnosticDetail,
            language: language
        ).title
    }

    public static func presentation(
        authorization: WeatherLocationAuthorization,
        diagnosticStatus: DiagnosticStatus?,
        diagnosticDetail: String?,
        language: ProductLanguage = .current
    ) -> WeatherEmptyStatePresentation {
        switch WeatherLocationAuthorizationPolicy.decision(for: authorization) {
        case .permissionDenied, .unavailable:
            return WeatherEmptyStatePresentation(
                title: ProductText.text(.weatherUnavailableLocationOff, language: language),
                detail: nil,
                systemImage: "location.slash"
            )
        case .requestAuthorizationAndLocation:
            return WeatherEmptyStatePresentation(
                title: ProductText.text(.weatherRefreshing, language: language),
                detail: nil,
                systemImage: "location.viewfinder"
            )
        case .requestLocation:
            if diagnosticStatus == .warning || diagnosticStatus == .failed {
                return WeatherEmptyStatePresentation(
                    title: ProductText.text(.weatherTemporarilyUnavailable, language: language),
                    detail: ProductText.text(.weatherRetryingLater, language: language),
                    systemImage: "cloud.slash"
                )
            }
            return WeatherEmptyStatePresentation(
                title: ProductText.text(.weatherRefreshing, language: language),
                detail: nil,
                systemImage: "location.viewfinder"
            )
        }
    }
}

public enum TodayWeatherRefreshPolicy {
    public static func shouldRefreshWeather(
        tick: Int,
        hasSnapshot: Bool,
        authorization: WeatherLocationAuthorization
    ) -> Bool {
        switch WeatherLocationAuthorizationPolicy.decision(for: authorization) {
        case .requestLocation:
            if hasSnapshot {
                return tick == 1 || tick % 900 == 0
            }
            return tick == 1 || tick % 10 == 0
        case .requestAuthorizationAndLocation:
            return tick == 1
        case .permissionDenied, .unavailable:
            return false
        }
    }
}

public struct HourlyForecast: Codable, Equatable, Sendable {
    public var time: Date
    public var temperature: Double
    public var weatherCode: Int

    public init(time: Date, temperature: Double, weatherCode: Int) {
        self.time = time
        self.temperature = temperature
        self.weatherCode = weatherCode
    }

    public var description: WeatherDescription {
        WeatherCodeDescription.describe(weatherCode)
    }
}

public struct WeatherSnapshot: Codable, Equatable, Sendable {
    public var temperature: Double
    public var apparentTemperature: Double
    public var weatherCode: Int
    public var hourly: [HourlyForecast]
    public var fetchedAt: Date

    public init(
        temperature: Double,
        apparentTemperature: Double,
        weatherCode: Int,
        hourly: [HourlyForecast],
        fetchedAt: Date
    ) {
        self.temperature = temperature
        self.apparentTemperature = apparentTemperature
        self.weatherCode = weatherCode
        self.hourly = Array(hourly.prefix(6))
        self.fetchedAt = fetchedAt
    }

    public var description: WeatherDescription {
        WeatherCodeDescription.describe(weatherCode)
    }

    public func isStale(asOf date: Date, cacheDuration: TimeInterval) -> Bool {
        date.timeIntervalSince(fetchedAt) > cacheDuration
    }
}
