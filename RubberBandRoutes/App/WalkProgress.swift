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
    private var roadAdjustment: Double?
    private var direct = 0.0
    private var suffix = 0.0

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
            along = 0; walkedAtMatch = walked; request = nil; roadAdjustment = nil
            remaining = after
            return
        }

        // Bound the match by the distance actually walked, so crossing a later arm
        // of the loop cannot instantly mark that arm as traversed.
        let limit = along + max(0, walked - walkedAtMatch) + 35
        let match = leg.match(current, before:limit, after:max(0, along - 25))
        if let match, match.gap <= max(18, fix.horizontalAccuracy + 8) {
            along = max(along, match.along)
            walkedAtMatch = walked
            remaining = max(0,leg.meters - along) + after
            request = nil; roadAdjustment = nil
        } else {
            estimateReturn(from: fix, to: leg.destination, following:after)
        }
    }

    private mutating func estimateReturn(from fix: CLLocation, to destination: CLLocationCoordinate2D, following: Double) {
        direct = MKMapPoint(fix.coordinate).distance(to:MKMapPoint(destination))
        suffix = following
        remaining = direct + (roadAdjustment ?? 0) + following
        if direct < 10 { request = nil; roadAdjustment = nil; remaining = following; return }
        if let request {
            let movement = MKMapPoint(fix.coordinate).distance(to:MKMapPoint(request.from))
            let age = fix.timestamp.timeIntervalSince(request.date)
            if age < 12 || (movement < 40 && age < 60) { return }
        }
        request = ReturnRequest(from:fix.coordinate,destination:destination,date:fix.timestamp)
    }

    mutating func applyRoadDistance(_ distance: Double, for sample: ReturnRequest) {
        guard request?.id == sample.id else { return }
        let straight = MKMapPoint(sample.from).distance(to:MKMapPoint(sample.destination))
        roadAdjustment = max(0,distance - straight)
        remaining = direct + (roadAdjustment ?? 0) + suffix
    }
}

private extension WalkingLeg {
    func match(_ location: MKMapPoint, before limit: Double, after lower: Double) -> (along: Double,gap: Double)? {
        let points = path.map(MKMapPoint.init)
        let lengths = zip(points,points.dropFirst()).map { $0.distance(to:$1) }
        let total = lengths.reduce(0,+)
        guard total > 0 else { return nil }
        var offset = 0.0
        var best: (along: Double,gap: Double)?
        for (i,length) in lengths.enumerated() {
            let a = points[i], b = points[i+1]
            let dx = b.x-a.x, dy = b.y-a.y
            let squared = dx*dx + dy*dy
            guard squared > 0 else { continue }
            let t = min(1,max(0,((location.x-a.x)*dx + (location.y-a.y)*dy)/squared))
            let position = (offset + length*t) * meters/total
            offset += length
            if position < lower || position > limit { continue }
            let gap = location.distance(to:MKMapPoint(x:a.x+t*dx,y:a.y+t*dy))
            if gap < (best?.gap ?? .infinity) { best = (position,gap) }
        }
        return best
    }
}
