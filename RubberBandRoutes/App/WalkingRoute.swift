import MapKit

struct WalkingLeg {
    let destination: CLLocationCoordinate2D
    let path: [CLLocationCoordinate2D]
    let meters: Double
    var turns: [WalkingTurn] = []
}

struct WalkingLoop {
    let legs: [WalkingLeg]
    var meters: Double { legs.reduce(0) { $0 + $1.meters } }
    var path: [CLLocationCoordinate2D] { legs.flatMap(\.path) }
}

@MainActor
final class WalkingDirections {
    private struct Key: Hashable {
        let a: Int, b: Int, c: Int, d: Int
        init(_ start: CLLocationCoordinate2D, _ end: CLLocationCoordinate2D) {
            a = Int((start.latitude * 100000).rounded())
            b = Int((start.longitude * 100000).rounded())
            c = Int((end.latitude * 100000).rounded())
            d = Int((end.longitude * 100000).rounded())
        }
    }
    private var cache: [Key: WalkingLeg] = [:]

    func leg(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async throws -> WalkingLeg {
        try Task.checkCancellation()
        let key = Key(from, to)
        if let leg = cache[key] { return leg }
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: to))
        request.transportType = .walking
        let directions = MKDirections(request: request)
        let response = try await withTaskCancellationHandler {
            try await directions.calculate()
        } onCancel: {
            directions.cancel()
        }
        try Task.checkCancellation()
        guard let route = response.routes.first, route.polyline.pointCount >= 2 else {
            throw MKError(.directionsNotFound)
        }
        let points = route.polyline.points()
        let geometry = (0..<route.polyline.pointCount).map { points[$0].coordinate }
        let leg = WalkingLeg(destination: to, path: geometry, meters: route.distance, turns: WalkingTurn.steps(on: route))
        cache[key] = leg
        return leg
    }

    func path(through vertices: [CLLocationCoordinate2D]) async throws -> WalkingLoop {
        guard vertices.count >= 2 else { throw MKError(.directionsNotFound) }
        var legs: [WalkingLeg] = []
        for (from,to) in zip(vertices,vertices.dropFirst()) {
            legs.append(try await leg(from: from, to: to))
        }
        return WalkingLoop(legs: legs)
    }
}
