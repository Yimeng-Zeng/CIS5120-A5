import CoreLocation
import MapKit

@MainActor
final class RunLocation: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published private(set) var locationHint = "Finding your current location…"
    @Published private(set) var fix: CLLocation?
    @Published private(set) var tracks: [[CLLocationCoordinate2D]] = []
    @Published private(set) var acceptedFix: CLLocation?
    @Published private(set) var meters = 0.0
    @Published private(set) var elapsed = 0.0
    @Published private(set) var activeSince: Date?
    @Published private(set) var issue: String?
    var onWalkFix: ((CLLocation) -> Void)?
    private var lastAccepted: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .fitness
        manager.distanceFilter = 3
    }

    func locate() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: manager.startUpdatingLocation()
        default: break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            issue = nil
            locationHint = manager.accuracyAuthorization == .reducedAccuracy
                ? "Enable Precise Location in Settings to place your start." : "Finding your current location…"
            manager.startUpdatingLocation()
        case .denied, .restricted:
            fix = nil
            pause()
            locationHint = "Allow location in Settings to use your position as the start and finish."
            issue = locationHint
        default: break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for location in locations where (0...50).contains(location.horizontalAccuracy) && abs(location.timestamp.timeIntervalSinceNow) < 15 {
            issue = nil
            fix = location
            guard let activeSince, location.timestamp >= activeSince, location.horizontalAccuracy <= 25 else { continue }
            if let prior = lastAccepted {
                let distance = prior.distance(from: location)
                let interval = location.timestamp.timeIntervalSince(prior.timestamp)
                guard interval > 0, distance >= 3 else { continue }
                if interval > 35 && distance > 30 {
                    // Reacquire after a GPS gap without drawing or counting an unobserved crossing.
                    lastAccepted = nil
                } else {
                    guard distance / interval < 12 else { continue }
                    meters += distance
                }
            }
            if lastAccepted == nil { tracks.append([location.coordinate]) }
            else { tracks[tracks.count-1].append(location.coordinate) }
            lastAccepted = location
            acceptedFix = location
            onWalkFix?(location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if let error = error as? CLError, error.code == .denied {
            fix = nil
            pause()
            issue = "Location permission is unavailable. Open Settings to allow access."
        } else {
            issue = "GPS is temporarily unavailable. Move outdoors and retry location."
        }
        locationHint = issue ?? "Finding your current location…"
    }

    func begin() {
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.pausesLocationUpdatesAutomatically = false
        tracks = []
        acceptedFix = nil
        meters = 0
        elapsed = 0
        resume()
        if let fix, (0...25).contains(fix.horizontalAccuracy), abs(fix.timestamp.timeIntervalSinceNow) < 15 {
            lastAccepted = fix
            tracks = [[fix.coordinate]]
        }
    }
    func resume() { lastAccepted = nil; activeSince = Date(); locate() }
    func pause() {
        if let activeSince { elapsed += Date().timeIntervalSince(activeSince) }
        activeSince = nil
        lastAccepted = nil
    }
    func stop() {
        onWalkFix = nil
        pause()
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
    }
    func seconds(at date: Date) -> Double { elapsed + (activeSince.map { date.timeIntervalSince($0) } ?? 0) }
}
