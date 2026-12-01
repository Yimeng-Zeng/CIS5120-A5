import MapKit

extension WalkingDirections {
    /// Required vertices stay in order. Additional shaping points are used only to fill the budget.
    func plannedLoop(through required: [CLLocationCoordinate2D], target: Double, finish: CLLocationCoordinate2D? = nil) async throws -> WalkingLoop {
        guard let origin = required.first else { throw MKError(.directionsNotFound) }
        let home = finish ?? origin
        let itinerary = required + [home]
        let closedAtOrigin = MKMapPoint(origin).distance(to: MKMapPoint(home)) < 2
        let base = required.count > 1 || !closedAtOrigin ? try await path(through: itinerary) : nil
        if let base, base.meters >= target * 0.90 { return base }

        // Replace the longest leg with a wider path while keeping the other legs intact.
        let index = base?.legs.enumerated().max(by: { $0.element.meters < $1.element.meters })?.offset ?? 0
        let start = MKMapPoint(required[index])
        let end = MKMapPoint(itinerary[index + 1])
        let scale = MKMapPointsPerMeterAtLatitude(origin.latitude)
        let chord = start.distance(to: end)
        let fixedLength = (base?.meters ?? 0) - (base?.legs[index].meters ?? 0)
        let desired = target - fixedLength
        let candidates = shapeCandidates(start: start, end: end, chord: chord, scale: scale,
                                         desired: desired, campusOnly: required.allSatisfy(Campus.contains))
        var best = base
        var streetFactor = 1.28
        var used = Set<Int>()
        for _ in 0..<5 {
            try Task.checkCancellation()
            guard let i = candidates.indices.filter({ !used.contains($0) }).min(by: {
                abs(candidates[$0].length * streetFactor - desired) < abs(candidates[$1].length * streetFactor - desired)
            }) else { break }
            used.insert(i)
            var vertices = itinerary
            vertices.insert(contentsOf: candidates[i].points, at: index + 1)
            do {
                let candidate = try await path(through: vertices)
                let addedLegs = candidate.legs[index..<(index + 3)]
                // Keep generated detours within the campus study area when the required stops are there.
                if required.allSatisfy(Campus.contains),
                   addedLegs.contains(where: { !$0.path.allSatisfy(Campus.contains) }) { continue }
                if abs(candidate.meters - target) < (best.map { abs($0.meters - target) } ?? .infinity) { best = candidate }
                if abs(candidate.meters - target) <= target * 0.10 { return candidate }
                streetFactor = min(3, max(1, (candidate.meters - fixedLength) / candidates[i].length))
            } catch {
                try Task.checkCancellation()
                if (error as NSError).domain == MKErrorDomain,
                   (error as NSError).code == MKError.Code.directionsNotFound.rawValue { continue }
                if let best { return best }
                throw error
            }
        }
        guard let best else { throw MKError(.directionsNotFound) }
        return best
    }

    private struct Shape {
        let points: [CLLocationCoordinate2D]
        let length: Double
    }

    private func shapeCandidates(start: MKMapPoint, end: MKMapPoint, chord: Double, scale: Double,
                                 desired: Double, campusOnly: Bool) -> [Shape] {
        var choices: [Shape] = []
        let midpoint = MKMapPoint(x:(start.x + end.x)/2, y:(start.y + end.y)/2)
        let direction = atan2(end.y - start.y, end.x - start.x)
        let headings = chord < 1 ? (0..<12).map { Double($0) * .pi / 6 } : [direction, direction + .pi]
        for step in 1...30 {
            let radius = desired * Double(step) / 100 * scale
            for heading in headings {
                // Two points on the same side of the chord form a loop with distinct outward and return arms.
                let u = CGPoint(x:cos(heading), y:sin(heading))
                let v = CGPoint(x:-u.y, y:u.x)
                let sign: Double = chord < 1 || heading == direction ? 1 : -1
                // chord is already measured in meters; convert it to map points once.
                let halfWidth = max(radius * 0.50, chord * scale / 4)
                let a = MKMapPoint(x:midpoint.x - sign*u.x*halfWidth + v.x*radius,
                                   y:midpoint.y - sign*u.y*halfWidth + v.y*radius)
                let b = MKMapPoint(x:midpoint.x + sign*u.x*halfWidth + v.x*radius,
                                   y:midpoint.y + sign*u.y*halfWidth + v.y*radius)
                let points = [a.coordinate, b.coordinate]
                if !campusOnly || points.allSatisfy(Campus.contains) {
                    let length = start.distance(to:a) + a.distance(to:b) + b.distance(to:end)
                    choices.append(Shape(points:points, length:length))
                }
            }
        }
        return choices
    }
}
