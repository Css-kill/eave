import Foundation

public enum WeatherEndpointKind: Equatable, Sendable {
    case openMeteo
    case metNorway
}

public struct WeatherRequestEndpoint: Equatable, Sendable {
    public var kind: WeatherEndpointKind
    public var url: URL
    public var timeout: TimeInterval
    public var headers: [String: String]

    public init(kind: WeatherEndpointKind, url: URL, timeout: TimeInterval, headers: [String: String] = [:]) {
        self.kind = kind
        self.url = url
        self.timeout = timeout
        self.headers = headers
    }
}

public enum WeatherRequestPlan {
    public static func endpoints(latitude: Double, longitude: Double) -> [WeatherRequestEndpoint] {
        var endpoints: [WeatherRequestEndpoint] = []

        if let openMeteoURL = openMeteoURL(latitude: latitude, longitude: longitude) {
            endpoints.append(WeatherRequestEndpoint(
                kind: .openMeteo,
                url: openMeteoURL,
                timeout: 4
            ))
        }

        if let metNorwayURL = metNorwayURL(latitude: latitude, longitude: longitude) {
            endpoints.append(WeatherRequestEndpoint(
                kind: .metNorway,
                url: metNorwayURL,
                timeout: 7,
                headers: [
                    "User-Agent": "Eave/0.1 (local macOS weather fallback)"
                ]
            ))
        }

        return endpoints
    }

    private static func openMeteoURL(latitude: Double, longitude: Double) -> URL? {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: coordinate(latitude)),
            URLQueryItem(name: "longitude", value: coordinate(longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,weather_code"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code"),
            URLQueryItem(name: "forecast_hours", value: "6")
        ]
        return components?.url
    }

    private static func metNorwayURL(latitude: Double, longitude: Double) -> URL? {
        var components = URLComponents(string: "https://api.met.no/weatherapi/locationforecast/2.0/compact")
        components?.queryItems = [
            URLQueryItem(name: "lat", value: coordinate(latitude)),
            URLQueryItem(name: "lon", value: coordinate(longitude))
        ]
        return components?.url
    }

    private static func coordinate(_ value: Double) -> String {
        String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
