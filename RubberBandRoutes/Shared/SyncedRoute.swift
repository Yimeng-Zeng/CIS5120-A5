import Foundation

struct RoutePoint: Codable, Equatable {
    let latitude: Double
    let longitude: Double
}

struct RouteStop: Codable, Equatable, Identifiable {
    var id: String { name }
    let name: String
    let point: RoutePoint
}

/// A bounded overview of the entire loop, not just the next turn. The phone retains
/// full-resolution geometry for navigation. Endpoints survive overview sampling.
struct SyncedRoute: Codable, Equatable {
    let id: UUID
    let meters: Double
    let points: [RoutePoint]
    let stops: [RouteStop]

    init(id: UUID, meters: Double, points: [RoutePoint], stops: [RouteStop]) {
        self.id = id
        self.meters = meters
        self.points = Self.overview(points)
        self.stops = Array(stops.prefix(30))
    }

    static func overview(_ points: [RoutePoint], limit: Int = 400) -> [RoutePoint] {
        guard limit >= 2 else { return Array(points.prefix(max(0, limit))) }
        guard points.count > limit else { return points }
        return (0..<limit).map { index in
            points[Int((Double(index) * Double(points.count - 1) / Double(limit - 1)).rounded())]
        }
    }
}

enum HapticPreference: String, CaseIterable, Identifiable {
    case all, immediate, off
    static let storageKey = "turnHaptics"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "Approach + turn"
        case .immediate: return "At the turn only"
        case .off: return "Off"
        }
    }
    func allows(_ stage: CueStage) -> Bool {
        self == .all || (self == .immediate && stage == .immediate)
    }
}
