import CoreLocation
import Foundation
import NotchCommandCenterCore

final class WeatherProvider: NSObject, CLLocationManagerDelegate, @unchecked Sendable {
    private let manager = CLLocationManager()
    private let cacheStore: WeatherCacheStoring
    private var completion: ((WeatherSnapshot?, DiagnosticItem) -> Void)?
    private var cachedSnapshot: WeatherSnapshot?
    private let cacheDuration: TimeInterval = 15 * 60
    private let requestTimeout: TimeInterval = 12
    private var activeRequestID: UUID?

    init(cacheStore: WeatherCacheStoring = JSONWeatherCacheStore()) {
        self.cacheStore = cacheStore
        self.cachedSnapshot = cacheStore.load()
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
    }

    func refresh(force: Bool, completion: @escaping (WeatherSnapshot?, DiagnosticItem) -> Void) {
        if
            !force,
            let cachedSnapshot,
            Date().timeIntervalSince(cachedSnapshot.fetchedAt) < cacheDuration
        {
            completion(cachedSnapshot, DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .ok, detail: "Cached forecast"))
            return
        }

        self.completion = completion
        let requestID = UUID()
        switch Self.authorizationDecision(for: manager.authorizationStatus) {
        case .requestAuthorizationAndLocation:
            activeRequestID = requestID
            scheduleTimeout(for: requestID)
            manager.requestWhenInUseAuthorization()
            manager.requestLocation()
        case .requestLocation:
            activeRequestID = requestID
            scheduleTimeout(for: requestID)
            manager.requestLocation()
        case .permissionDenied:
            completion(cachedSnapshot, DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .warning, detail: cacheAwareDetail(ProductText.text(.weatherUnavailableLocationOff))))
            activeRequestID = nil
            self.completion = nil
        case .unavailable:
            completion(cachedSnapshot, DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .warning, detail: cacheAwareDetail("Location status unavailable")))
            activeRequestID = nil
            self.completion = nil
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard completion != nil else { return }
        switch Self.authorizationDecision(for: manager.authorizationStatus) {
        case .requestAuthorizationAndLocation:
            break
        case .requestLocation:
            manager.requestLocation()
        case .permissionDenied:
            finish(snapshot: cachedSnapshot, diagnostic: DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .warning, detail: cacheAwareDetail(ProductText.text(.weatherUnavailableLocationOff))))
        case .unavailable:
            finish(snapshot: cachedSnapshot, diagnostic: DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .warning, detail: cacheAwareDetail("Location status unavailable")))
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            finish(snapshot: cachedSnapshot, diagnostic: DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .warning, detail: cacheAwareDetail("Location unavailable")))
            return
        }
        fetchWeather(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
            finish(snapshot: cachedSnapshot, diagnostic: DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .warning, detail: cacheAwareDetail(error.localizedDescription)))
    }

    private func fetchWeather(latitude: Double, longitude: Double) {
        let endpoints = WeatherRequestPlan.endpoints(latitude: latitude, longitude: longitude)
        guard !endpoints.isEmpty else {
            finish(snapshot: cachedSnapshot, diagnostic: DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .failed, detail: "No weather endpoint available"))
            return
        }

        fetchWeather(from: ArraySlice(endpoints), lastError: nil)
    }

    private func fetchWeather(from endpoints: ArraySlice<WeatherRequestEndpoint>, lastError: String?) {
        guard let endpoint = endpoints.first else {
            finishWithCacheWarning(lastError ?? "Weather response was empty")
            return
        }

        var request = URLRequest(url: endpoint.url, timeoutInterval: endpoint.timeout)
        endpoint.headers.forEach { key, value in
            request.setValue(value, forHTTPHeaderField: key)
        }

        URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            if let error {
                self?.fetchWeather(from: endpoints.dropFirst(), lastError: error.localizedDescription)
                return
            }
            guard let data else {
                self?.fetchWeather(from: endpoints.dropFirst(), lastError: "Weather response was empty")
                return
            }
            do {
                let snapshot = try Self.decodeSnapshot(data, endpoint: endpoint)
                self?.cachedSnapshot = snapshot
                self?.cacheStore.save(snapshot)
                self?.finish(snapshot: snapshot, diagnostic: DiagnosticItem(name: ProductText.text(.weatherGeneric), status: .ok, detail: "Updated forecast via \(endpoint.kind.diagnosticName)"))
            } catch {
                self?.fetchWeather(from: endpoints.dropFirst(), lastError: error.localizedDescription)
            }
        }.resume()
    }

    private static func decodeSnapshot(_ data: Data, endpoint: WeatherRequestEndpoint) throws -> WeatherSnapshot {
        switch endpoint.kind {
        case .openMeteo:
            let payload = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
            return try payload.snapshot()
        case .metNorway:
            return try WeatherPayloadDecoder.decodeMetNoLocationForecast(data)
        }
    }

    private func finishWithCacheWarning(_ message: String) {
        let detail = cacheAwareDetail(message)
        finish(snapshot: cachedSnapshot, diagnostic: DiagnosticItem(name: ProductText.text(.weatherGeneric), status: cachedSnapshot == nil ? .warning : .ok, detail: detail))
    }

    private func scheduleTimeout(for requestID: UUID) {
        DispatchQueue.main.asyncAfter(deadline: .now() + requestTimeout) { [weak self] in
            guard
                let self,
                self.activeRequestID == requestID,
                self.completion != nil
            else { return }

            let diagnostic = DiagnosticItem(
                name: ProductText.text(.weatherGeneric),
                status: self.cachedSnapshot == nil ? .warning : .ok,
                detail: self.cacheAwareDetail(ProductText.text(.weatherRequestTimedOut))
            )
            self.finish(snapshot: self.cachedSnapshot, diagnostic: diagnostic)
        }
    }

    private func cacheAwareDetail(_ message: String) -> String {
        guard let cachedSnapshot else { return message }
        let cacheLabel = cachedSnapshot.isStale(asOf: Date(), cacheDuration: cacheDuration) ? "stale" : "cached"
        return "Showing \(cacheLabel) forecast: \(message)"
    }

    private func finish(snapshot: WeatherSnapshot?, diagnostic: DiagnosticItem) {
        let completion = completion
        self.completion = nil
        activeRequestID = nil
        DispatchQueue.main.async {
            completion?(snapshot, diagnostic)
        }
    }

    private static func authorizationDecision(for status: CLAuthorizationStatus) -> WeatherLocationAuthorizationDecision {
        WeatherLocationAuthorizationPolicy.decision(for: weatherAuthorization(from: status))
    }

    private static func weatherAuthorization(from status: CLAuthorizationStatus) -> WeatherLocationAuthorization {
        switch status {
        case .notDetermined:
            return .notDetermined
        case .authorizedWhenInUse:
            return .authorizedWhenInUse
        case .authorizedAlways:
            return .authorizedAlways
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .unavailable
        }
    }
}

private extension WeatherEndpointKind {
    var diagnosticName: String {
        switch self {
        case .openMeteo:
            return "Open-Meteo"
        case .metNorway:
            return "MET Norway"
        }
    }
}

private struct OpenMeteoResponse: Decodable {
    var current: Current
    var hourly: Hourly

    struct Current: Decodable {
        var temperature2m: Double
        var apparentTemperature: Double
        var weatherCode: Int

        enum CodingKeys: String, CodingKey {
            case temperature2m = "temperature_2m"
            case apparentTemperature = "apparent_temperature"
            case weatherCode = "weather_code"
        }
    }

    struct Hourly: Decodable {
        var time: [String]
        var temperature2m: [Double]
        var weatherCode: [Int]

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case weatherCode = "weather_code"
        }
    }

    func snapshot(now: Date = Date()) throws -> WeatherSnapshot {
        let forecasts = zip3(hourly.time, hourly.temperature2m, hourly.weatherCode).compactMap { time, temperature, code in
            parseOpenMeteoDate(time).map { HourlyForecast(time: $0, temperature: temperature, weatherCode: code) }
        }
        return WeatherSnapshot(
            temperature: current.temperature2m,
            apparentTemperature: current.apparentTemperature,
            weatherCode: current.weatherCode,
            hourly: forecasts,
            fetchedAt: now
        )
    }

    private func parseOpenMeteoDate(_ value: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return formatter.date(from: value)
    }

    private func zip3<A, B, C>(_ first: [A], _ second: [B], _ third: [C]) -> [(A, B, C)] {
        let count = min(first.count, second.count, third.count)
        return (0..<count).map { (first[$0], second[$0], third[$0]) }
    }
}
