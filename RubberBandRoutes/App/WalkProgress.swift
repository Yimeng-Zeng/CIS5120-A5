import MapKit
import SwiftUI

enum BandState {
    case green, yellow, red

    init(projected: Double, goal: Double) {
        if projected >= 1.5 * goal { self = .red }
        else if projected >= 1.2 * goal { self = .yellow }
        else { self = .green }
    }

    var color: Color {
        switch self { case .green: .slack; case .yellow: .taut; case .red: .stretch }
    }
    var label: String {
        switch self { case .green: "Slack"; case .yellow: "Taut"; case .red: "Stretching" }
    }
}

struct ReturnRequest: Identifiable {
    let id = UUID()
    let from: CLLocationCoordinate2D
    let destination: CLLocationCoordinate2D
    let date: Date
}

/// Distance remaining on the active leg plus all subsequent legs, in walking order.
struct WalkProgress {
    private(set) var index = 0
    private(set) var along = 0.0
    private var walkedAtMatch = 0.0
    private(set) var remaining: Double
    private(set) var request: ReturnRequest?
    private var nextVertex = 0
    private var projection: CLLocationCoordinate2D?

    init(remaining: Double = 0, walked: Double = 0) {
        self.remaining = remaining
        walkedAtMatch = walked
    }

    mutating func advance(_ fix: CLLocation, walked: Double, on route: WalkingLoop) {
        guard index < route.legs.count else {
            // Moving away again after reaching home still adds the walk back.
            if let home = route.legs.last?.destination { estimateReturn(from: fix, to: home, following: 0) }
            return
        }
        let leg = route.legs[index]
        let current = MKMapPoint(fix.coordinate)
        let end = MKMapPoint(leg.path.last ?? leg.destination)
        let after = route.legs.dropFirst(index + 1).reduce(0) { $0 + $1.meters }
        // At a leg junction, retain the incoming leg long enough to issue the 15 m turn cue.
        let next = index + 1
        let isTurn = next < route.legs.count && WalkingTurn.direction(incoming: leg.path, outgoing: route.legs[next].path) != nil
        let arrivalRadius = isTurn ? max(7, min(10, fix.horizontalAccuracy)) : max(10, min(22, fix.horizontalAccuracy))
        if current.distance(to:end) <= arrivalRadius {
            index += 1
            along = 0; walkedAtMatch = walked; request = nil
            nextVertex = 0; projection = nil
            remaining = after
            return
        }

        // Bound the match by the distance actually walked, so crossing a later arm
        // of the loop cannot instantly mark that arm as traversed.
        let limit = along + max(0, walked - walkedAtMatch) + 35
        let match = leg.match(current, before:limit, after:max(0, along - 25))
        if let match, match.gap <= max(18, fix.horizontalAccuracy + 8) {
            if match.along >= along {
                along = match.along
                nextVertex = match.nextVertex
                projection = match.point.coordinate
            }
            walkedAtMatch = walked
            remaining = max(0,leg.meters - along) + after
            request = nil
        } else {
            estimateReturn(from: fix, to: leg.destination, following:after)
        }
    }

    /// Trim completed legs and the covered portion of the active leg from the preview line.
    func remainingPath(on route: WalkingLoop, from current: CLLocationCoordinate2D?) -> [CLLocationCoordinate2D] {
        guard request == nil, index < route.legs.count else { return [] }
        var points = [current, projection].compactMap { $0 }
        points.append(contentsOf: route.legs[index].path.dropFirst(nextVertex))
        for leg in route.legs.dropFirst(index + 1) { points.append(contentsOf: leg.path) }
        return points
    }

    private mutating func estimateReturn(from fix: CLLocation, to destination: CLLocationCoordinate2D,
                                         following: Double) {
        let direct = MKMapPoint(fix.coordinate).distance(to: MKMapPoint(destination))
        remaining = direct + following
        if direct < 10 { request = nil; remaining = following; return }
        if let request {
            let movement = MKMapPoint(fix.coordinate).distance(to:MKMapPoint(request.from))
            let age = fix.timestamp.timeIntervalSince(request.date)
            if age < 12 || (movement < 40 && age < 60) { return }
        }
        request = ReturnRequest(from:fix.coordinate,destination:destination,date:fix.timestamp)
    }

    /// Keep every later leg, including the original finish. Validate a late response against
    /// the latest accepted fix before exposing its geometry, budget and turns together.
    mutating func rerouted(with leg: WalkingLeg, for sample: ReturnRequest, on route: WalkingLoop,
                           latest: CLLocation, walked: Double, departureMeters: Double) -> WalkingLoop? {
        guard request?.id == sample.id else { return nil }
        let replacement = WalkingLoop(legs: [leg] + route.legs.dropFirst(index + 1))
        var updated = WalkProgress(remaining: replacement.meters, walked: departureMeters)
        updated.advance(latest, walked: walked, on: replacement)
        guard updated.request == nil else { return nil }
        self = updated
        return replacement
    }

}

private struct RouteMatch {
    let along: Double
    let gap: Double
    let nextVertex: Int
    let point: MKMapPoint
}

private extension WalkingLeg {
    func match(_ location: MKMapPoint, before limit: Double, after lower: Double) -> RouteMatch? {
        let points = path.map(MKMapPoint.init)
        let lengths = zip(points,points.dropFirst()).map { $0.distance(to:$1) }
        let total = lengths.reduce(0,+)
        guard total > 0 else { return nil }
        var offset = 0.0
        var best: RouteMatch?
        for (i,length) in lengths.enumerated() {
            let a = points[i], b = points[i+1]
            let dx = b.x-a.x, dy = b.y-a.y
            let squared = dx*dx + dy*dy
            guard squared > 0 else { continue }
            let t = min(1,max(0,((location.x-a.x)*dx + (location.y-a.y)*dy)/squared))
            let position = (offset + length*t) * meters/total
            offset += length
            if position < lower || position > limit { continue }
            let point = MKMapPoint(x: a.x + t*dx, y: a.y + t*dy)
            let gap = location.distance(to: point)
            if gap < (best?.gap ?? .infinity) {
                best = RouteMatch(along: position, gap: gap, nextVertex: i + 1, point: point)
            }
        }
        return best
    }
}
