import MapKit
import SwiftUI

struct CampusMapScreen: View {
    let goal: Goal
    let back: () -> Void
    let link: CompanionLink
    @State private var routeID = UUID()
    @State private var proposalID: UUID?
    @StateObject private var location = RunLocation()
    @State private var rerouteTask: Task<Void, Never>?
    @State private var planner = WalkingDirections()
    @State private var stopList: [CampusPlace] = []
    @State private var vertices: [CLLocationCoordinate2D] = []
    @State private var loop: WalkingLoop?
    @State private var savedLoop: WalkingLoop?
    @State private var savedStops: [CampusPlace] = []
    @State private var savedVertices: [CLLocationCoordinate2D] = []
    @State private var running = false
    @State private var busy = false
    @State private var failure: String?
    @State private var requestID = 0
    @State private var startPoint: CLLocationCoordinate2D?
    @State private var startAfterRouting = false
    @State private var pausedBeforeEdit = false
    @State private var progress = WalkProgress()
    @State private var savedProgress = WalkProgress()
    @State private var visitedStops: Set<String> = []
    private var displayLength: Double { loop?.meters ?? goal.meters }
    private var editingStretch: Bool { savedLoop != nil }
    private var projected: Double { running ? location.meters + progress.remaining : displayLength }
    private var bandState: BandState { BandState(projected:projected, goal:goal.meters) }
    private var budgetLabel: String {
        let difference = goal.meters - projected
        return goal.distance(abs(difference)) + " " + goal.unit + (difference >= 0 ? " to spare" : " over")
    }

    private var wristState: WristState {
        guard running else {
            return WristState(mode: .ready, amount: "", detail: "\(goal.distance(displayLength)) \(goal.unit) loop")
        }
        if editingStretch, !busy, let proposalID {
            let delta = max(0, progress.remaining - savedProgress.remaining)
            let minutes = Int((delta / Goal.metersPerMile * goal.secondsPerMile / 60).rounded())
            return WristState(mode: .proposal, band: .stretching, amount: "+\(goal.distance(delta)) \(goal.unit)",
                              detail: "+\(minutes) min · paused", proposalID: proposalID)
        }
        let paused = location.activeSince == nil
        let band: WristState.Band
        switch bandState { case .green: band = .slack; case .yellow: band = .taut; case .red: band = .stretching }
        let delta = goal.meters - projected
        let cue = paused ? nil : loop.flatMap { progress.turnCue(on: $0, routeID: routeID) }
        return WristState(mode: paused ? .paused : .walking, band: band, amount: goal.distance(abs(delta)),
                          detail: goal.unit + (delta >= 0 ? " to spare" : " over"), cue: cue)
    }

    private var mapPosition: CLLocationCoordinate2D? {
        running ? (location.tracks.last?.last ?? startPoint) : location.fix?.coordinate
    }
    private var remainingPath: [CLLocationCoordinate2D] {
        guard let loop else { return [] }
        return running ? progress.remainingPath(on: loop, from: mapPosition) : loop.path
    }

    var body: some View {
        RouteMap(path: remainingPath, traces: running ? location.tracks : [], walking: running, bandColor: bandState.color,
                 stops: stopList, livePoint: mapPosition, start: startPoint,
                 following: running && location.activeSince != nil, editable: !busy && !editingStretch, pin: toggle, reshape: reshape)
            .ignoresSafeArea(edges:.top)
            .safeAreaInset(edge: .bottom,spacing:0) {
                if running {
                    TimelineView(.periodic(from:.now,by:1)) { timeline in
                        let delta = max(0, progress.remaining - savedProgress.remaining)
                        RunSheet(goal:goal, meters:location.meters, elapsed:location.seconds(at:timeline.date),
                                 paused:location.activeSince == nil,
                                 status: editingStretch ? "+\(goal.distance(delta)) \(goal.unit) · +\(Int((delta / Goal.metersPerMile * goal.secondsPerMile / 60).rounded())) min" : budgetLabel,
                                 detail: location.activeSince == nil && !editingStretch ? "Paused" : bandState.label,
                                 color:bandState.color, pendingStretch:editingStretch && !busy, togglePause:pause,undo:undo,keep:keep)
                    }.disabled(busy).background(.white)
                } else {
                    PlanSheet(goal:goal,length:displayLength,locationHint:location.fix == nil ? location.locationHint : nil,
                              stops:plannedStops,busy:busy,canStart:loop != nil && location.fix != nil,error:failure,
                              start:begin,retry:{ requestID += 1 },remove:toggle)
                }
            }
            .background(alignment: .bottom) {
                Color.white.frame(height: 1).ignoresSafeArea(edges: .bottom)
            }
            .overlay(alignment:.top) {
                ZStack {
                    HStack {
                        Button { location.stop(); back() } label: {
                            Image(systemName:"arrow.left").frame(width:50,height:50).background(.white,in:Circle())
                        }.accessibilityLabel("Back to setup")
                        Spacer()
                    }
                    Text("\(goal.distance(goal.meters)) \(goal.unit) · ~\(Int(goal.minutes.rounded())) min")
                        .font(.inter(15,"SemiBold")).padding(.horizontal,20).frame(height:50).background(.white,in:Capsule())
                }.foregroundStyle(Color.ink).padding(.horizontal,24).padding(.top,8)
            }
            .onChange(of: wristState, initial: true) { _, state in link.publish(state) }
            .task { location.locate() }
            .task(id:requestID) { await updateRoute() }
            .onReceive(location.$fix) { fix in
                guard !running, !startAfterRouting, let fix else { return }
                // Keep the planned origin current without routing on every few metres of GPS jitter.
                if let origin = startPoint, MKMapPoint(origin).distance(to: MKMapPoint(fix.coordinate)) < 25 { return }
                setOrigin(fix.coordinate)
                requestID += 1
            }
            .onDisappear { cancelReroute(); link.onChoice = nil; location.stop() }
            .alert("Route unavailable", isPresented: Binding(get:{ running && failure != nil },set:{ if !$0 { failure=nil } })) {
                Button("OK") { failure=nil }
            } message: { Text(failure ?? "") }
            .background(.white)
    }

    private var plannedStops: [PlannedStop] {
        vertices.compactMap { coordinate in
            guard let stop = stopList.first(where: { same($0.coordinate, coordinate) }) else { return nil }
            let distance = loop.flatMap { route in
                route.legs.firstIndex { same($0.destination,coordinate) }.map { index in
                    route.legs[...index].reduce(0) { $0 + $1.meters }
                }
            }
            return PlannedStop(place:stop,metersFromStart:distance)
        }
    }
    private func same(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Bool {
        abs(a.latitude-b.latitude) < 0.000001 && abs(a.longitude-b.longitude) < 0.000001
    }
    private func toggle(_ place: CampusPlace) {
        guard !busy, !editingStretch else { return }
        if running && stopList.contains(where: { $0.id == place.id }) { return }
        prepareEdit()
        if stopList.contains(where:{$0.id == place.id}) {
            stopList.removeAll { $0.id == place.id }
            if startPoint.map({ same($0, place.coordinate) }) != true {
                vertices.removeAll { same($0,place.coordinate) }
            }
        } else {
            stopList.append(place)
            insert(place.coordinate)
        }
        requestID += 1
    }
    private func reshape(_ coordinate: CLLocationCoordinate2D) {
        guard !busy, !editingStretch else { return }
        var number = 1
        while stopList.contains(where: { $0.name == "Pin " + String(number) }) { number += 1 }
        toggle(CampusPlace("Pin " + String(number),coordinate.latitude,coordinate.longitude))
    }
    private func insert(_ coordinate: CLLocationCoordinate2D) {
        guard !vertices.contains(where:{same($0,coordinate)}) else { return }
        guard startPoint != nil else {
            vertices.append(coordinate)
            return
        }
        let p = MKMapPoint(coordinate)
        let index = vertices.indices.min { i,j in
            func detour(_ i: Int) -> Double {
                let a = MKMapPoint(vertices[i]), b = MKMapPoint(vertices[(i+1) % vertices.count])
                return a.distance(to:p) + p.distance(to:b) - a.distance(to:b)
            }
            return detour(i) < detour(j)
        }
        vertices.insert(coordinate,at:index.map { $0+1 } ?? 0)
    }
    private func prepareEdit() {
        if running {
            cancelReroute()
            proposalID = UUID()
            savedProgress = progress
            savedLoop = loop; savedStops = stopList; savedVertices = vertices
            pausedBeforeEdit = location.activeSince == nil
            location.pause()
        }
    }
    private func undo() {
        guard let original = savedLoop else { return }
        progress = savedProgress
        loop = original; vertices = savedVertices; stopList = savedStops
        proposalID = nil
        savedLoop = nil
        if !pausedBeforeEdit { location.resume() }
    }
    private func keep() {
        guard !busy, let proposalID else { return }
        routeID = proposalID
        self.proposalID = nil
        savedLoop = nil
        if !pausedBeforeEdit { location.resume() }
    }
    private func pause() {
        if location.activeSince == nil {
            location.resume()
        } else {
            cancelReroute()
            location.pause()
        }
    }
    private func begin() {
        guard loop != nil, !busy, let fix = location.fix else { return }
        if let origin = startPoint, same(origin, fix.coordinate) {
            startWalk()
        } else {
            // Capture the departure point when Start is pressed, even if the user walked while planning.
            setOrigin(fix.coordinate)
            busy = true
            startAfterRouting = true
            requestID += 1
        }
    }

    private func record(_ fix: CLLocation) {
        guard running, !editingStretch, let loop else { return }
        let oldRequest = progress.request?.id
        progress.advance(fix, walked: location.meters, on: loop)
        for place in stopList where MKMapPoint(place.coordinate).distance(to: MKMapPoint(fix.coordinate)) < 25 {
            visitedStops.insert(place.id)
        }
        link.publish(wristState)
        guard progress.request?.id != oldRequest || (progress.request != nil && rerouteTask == nil) else { return }
        cancelReroute()
        if let sample = progress.request { reroute(from: sample, on: loop) }
    }

    private func cancelReroute() {
        rerouteTask?.cancel()
        rerouteTask = nil
    }

    private func reroute(from sample: ReturnRequest, on original: WalkingLoop) {
        rerouteTask = Task { @MainActor in
            var delay = 15
            while !Task.isCancelled, progress.request?.id == sample.id, location.activeSince != nil, !editingStretch {
                // A failed request may be retried after the walker has moved.
                guard let departure = location.acceptedFix else { return }
                let departureMeters = location.meters
                if let leg = try? await planner.leg(from: departure.coordinate, to: sample.destination),
                   !Task.isCancelled, let latest = location.acceptedFix, progress.request?.id == sample.id,
                   location.activeSince != nil, !editingStretch {
                    if let updated = progress.rerouted(with: leg, for: sample, on: original,
                                                       latest: latest, walked: location.meters,
                                                       departureMeters: departureMeters) {
                        loop = updated
                        routeID = UUID()
                        link.publish(wristState)
                        return
                    }
                }
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                delay = min(60, delay * 2)
            }
        }
    }

    private func startWalk() {
        guard let loop else { return }
        progress = WalkProgress(remaining:loop.meters)
        visitedStops = []
        running = true
        link.onChoice = { id, choice in
            guard !busy, editingStretch, proposalID == id else { return }
            if choice == .keep { keep() } else { undo() }
            link.publish(wristState)
        }
        location.onWalkFix = record
        location.begin()
        link.publish(wristState)
        link.openWatchForWalk()
    }

    private func setOrigin(_ coordinate: CLLocationCoordinate2D) {
        var stops = vertices
        if startPoint != nil { stops.removeFirst() }
        if let old = startPoint, stopList.contains(where: { same($0.coordinate, old) }) {
            stops.insert(old, at: 0)
        }
        startPoint = coordinate
        vertices = [coordinate] + stops.filter { !same($0, coordinate) }
        loop = nil
    }

    @MainActor private func updateRoute() async {
        let ticket = requestID
        busy = true; failure = nil
        defer { if requestID == ticket { busy = false } }
        do {
            guard let origin = startPoint else { loop = nil; return }
            let result: WalkingLoop
            if running, let here = location.fix?.coordinate {
                let pending = plannedStops.map(\.place).filter { !visitedStops.contains($0.id) }
                let required = [here] + pending.map(\.coordinate).filter { !same($0,here) && !same($0,origin) }
                result = try await planner.plannedLoop(through:required, target:max(1,goal.meters-location.meters), finish:origin)
            } else {
                result = try await planner.plannedLoop(through:vertices,target:goal.meters)
            }
            try Task.checkCancellation()
            guard requestID == ticket else { return }
            loop = result
            if running { progress = WalkProgress(remaining:result.meters, walked:location.meters) }
            if startAfterRouting {
                startAfterRouting = false
                if location.fix != nil { startWalk() }
            }
        } catch {
            guard !Task.isCancelled, requestID == ticket else { return }
            startAfterRouting = false
            if editingStretch { undo() }
            failure = "Walking directions are unavailable. Check your connection and try again."
        }
    }
}
