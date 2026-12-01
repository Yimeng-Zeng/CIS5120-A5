import MapKit

/// Signed bearings at MapKit maneuver boundaries keep cues independent of the language of step instructions.
struct WalkingTurn {
    let offset: Double
    let direction: TurnDirection

    static func direction(incoming: [CLLocationCoordinate2D], outgoing: [CLLocationCoordinate2D]) -> TurnDirection? {
        guard let last = incoming.last, let first = outgoing.first else { return nil }
        let end = MKMapPoint(last), start = MKMapPoint(first)
        guard end.distance(to: start) < 25,
              let before = incoming.reversed().lazy.map(MKMapPoint.init).first(where: { $0.distance(to: end) >= 4 }),
              let after = outgoing.lazy.map(MKMapPoint.init).first(where: { $0.distance(to: start) >= 4 }) else { return nil }
        let ax = end.x - before.x, ay = end.y - before.y
        let bx = after.x - start.x, by = after.y - start.y
        let angle = atan2(ax * by - ay * bx, ax * bx + ay * by) * 180 / .pi
        // Ignore near-straight transitions and ambiguous U-turns.
        guard (30...155).contains(abs(angle)) else { return nil }
        return angle < 0 ? .left : .right
    }

    static func steps(on route: MKRoute) -> [WalkingTurn] {
        var turns: [WalkingTurn] = []
        var previous: [CLLocationCoordinate2D] = []
        var distance = 0.0
        for step in route.steps where step.polyline.pointCount >= 2 {
            let points = step.polyline.points()
            let path = (0..<step.polyline.pointCount).map { points[$0].coordinate }
            if let direction = direction(incoming: previous, outgoing: path) {
                turns.append(WalkingTurn(offset: distance, direction: direction))
            }
            distance += step.distance
            previous = path
        }
        return turns
    }
}

extension WalkProgress {
    func turnCue(on loop: WalkingLoop, routeID: UUID) -> TurnCue? {
        guard request == nil, index < loop.legs.count else { return nil }
        var start = -along
        for i in index..<loop.legs.count {
            let leg = loop.legs[i]
            if i > index, let direction = WalkingTurn.direction(incoming: loop.legs[i - 1].path, outgoing: leg.path),
               let cue = cue(direction, distance: start, id: "\(routeID)/\(i)/entry") { return cue }
            for (j, turn) in leg.turns.enumerated() {
                if let cue = cue(turn.direction, distance: start + turn.offset, id: "\(routeID)/\(i)/\(j)") { return cue }
            }
            start += leg.meters
            if start > 50 { break }
        }
        return nil
    }

    private func cue(_ direction: TurnDirection, distance: Double, id: String) -> TurnCue? {
        guard (0...50).contains(distance) else { return nil }
        return TurnCue(turnID: id, direction: direction, stage: distance <= 15 ? .immediate : .approaching)
    }
}
