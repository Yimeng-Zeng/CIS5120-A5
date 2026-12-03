import SwiftUI
import WatchKit
import MapKit

@main
struct RoutesWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchDelegate.self) private var delegate
    init() { registerInter() }

    var body: some Scene {
        WindowGroup { WorkoutFace(walk: delegate.walk) }
    }
}

private struct WorkoutFace: View {
    @ObservedObject var walk: WatchWalk
    @ObservedObject private var link: CompanionLink

    init(walk: WatchWalk) {
        self.walk = walk
        self.link = walk.link
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                WristFace(link: link)
                if link.update?.route != nil {
                    NavigationLink("Route overview") { WatchRouteView(link: link) }
                }
                NavigationLink("Haptic settings") { HapticSettings(walk: walk) }
                NavigationLink("Hello styles") { StyleGuideView() }
            }.background(Color.canvas).foregroundStyle(Color.ink)
        }
            .alert("Wrist-down cues", isPresented: Binding(get: { walk.workoutIssue != nil },
                                                          set: { if !$0 { walk.workoutIssue = nil } })) {
                Button("OK") { walk.workoutIssue = nil }
            } message: { Text(walk.workoutIssue ?? "") }
    }
}

private struct WristFace: View {
    @ObservedObject var link: CompanionLink

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
        ZStack {
            Color.canvas.ignoresSafeArea()
            if let update = link.update {
                let state = displayState(update, at: timeline.date)
                VStack(spacing: 6) {
                    if !link.reachable || !update.isFresh(at: timeline.date) {
                        Text(update.isFresh(at: timeline.date) ? "iPhone not live" : "Waiting for fresh iPhone progress")
                            .font(.inter(11)).foregroundStyle(Color.secondaryInk)
                        Text(update.date, style: .relative).font(.inter(11))
                        Button("Refresh") { link.requestCurrentState() }.font(.inter(12))
                    }
                    HStack(spacing: 6) {
                        Capsule().fill(color(state)).frame(width: 19, height: 5)
                        Text(label(state)).font(.inter(14, "SemiBold"))
                    }
                    if state.mode == .ready {
                        TimelineView(.everyMinute) { tick in
                            Text(tick.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                                .font(.inter(34, "Bold"))
                        }
                    } else if let cue = state.cue, cue.stage == .immediate {
                        Image(systemName: cue.direction == .left ? "arrow.turn.up.left" : "arrow.turn.up.right")
                            .font(.system(size: 28, weight: .bold))
                        Text(cue.direction == .left ? "Turn left" : "Turn right").font(.inter(20, "Bold"))
                    } else {
                        Text(state.amount).font(.inter(state.mode == .proposal ? 24 : 34, "Bold"))
                    }
                    Text(state.cue?.stage == .immediate ? "Next intersection" : state.detail)
                        .font(.inter(13)).foregroundStyle(Color.secondaryInk)
                    if state.mode == .proposal, let id = state.proposalID {
                        HStack(spacing: 6) {
                            choice("Undo", .undo, id)
                            choice("Keep", .keep, id)
                        }.disabled(!link.reachable)
                    }
                    if let issue = link.deliveryIssue { Text(issue).font(.inter(12)).fixedSize(horizontal: false, vertical: true) }
                }.lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 12)
            } else {
                Text("Open Rubber Band Routes on iPhone").font(.inter(15, "Medium"))
                    .multilineTextAlignment(.center).padding(12)
            }
        }
        .foregroundStyle(Color.ink)
        }

    }

    private func displayState(_ update: WristUpdate, at now: Date) -> WristState {
        var state = update.state
        if let date = update.cueDate, !(0...12).contains(now.timeIntervalSince(date)) { state.cue = nil }
        if !update.isFresh(at: now) { state.cue = nil }
        return state
    }

    private func label(_ state: WristState) -> String {
        switch state.mode {
        case .ready: return "Ready"
        case .paused: return "Paused"
        case .proposal: return "Stretching"
        case .finished: return "Walk complete"
        case .walking:
            if state.band == .stretching { return "Stretching" }
            if state.cue?.stage == .immediate || state.band == .taut { return "Taut" }
            return state.cue == nil ? "Slack" : "Tightening"
        }
    }

    private func color(_ state: WristState) -> Color {
        if state.mode == .proposal || state.band == .stretching { return .stretch }
        if state.cue?.stage == .immediate || state.band == .taut { return .taut }
        return .slack
    }

    private func choice(_ title: String, _ choice: StretchChoice, _ id: UUID) -> some View {
        Button { link.choose(choice, for: id) } label: {
            Text(title).font(.inter(14, "SemiBold")).frame(maxWidth: .infinity, minHeight: 34)
                .foregroundStyle(choice == .undo ? Color.ink : Color.canvas)
                .background(choice == .undo ? Color.canvas : Color.ink, in: Capsule())
                .overlay { Capsule().strokeBorder(Color.ink, lineWidth: 1) }
        }.buttonStyle(.plain)
    }
}

private struct WatchRouteView: View {
    @ObservedObject var link: CompanionLink
    var body: some View {
        Group {
        if let route = link.update?.route {
        VStack {
            Map {
                MapPolyline(coordinates: route.points.map(\.coordinate))
                    .stroke(Color.ink, lineWidth: 3)
                if let start = route.points.first {
                    Marker("Start / finish", coordinate: start.coordinate).tint(Color.slack)
                }
                ForEach(route.stops) { stop in
                    Marker(stop.name, coordinate: stop.point.coordinate).tint(Color.taut)
                }
                if let point = link.update?.state.position {
                    Annotation("Last phone position", coordinate: point.coordinate) {
                        Circle().fill(Color.ink).frame(width: 12, height: 12).overlay(Circle().stroke(.white, lineWidth: 2))
                    }
                }
            }
            Text("Route overview · position from iPhone").font(.inter(11))
        }
        } else {
            Text("Plan a loop on iPhone to see its overview here.")
                .font(.inter(15)).multilineTextAlignment(.center).padding()
        }
        }.navigationTitle("Your loop")
    }
}

private extension RoutePoint {
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
}

private struct HapticSettings: View {
    @ObservedObject var walk: WatchWalk
    @AppStorage(HapticPreference.storageKey) private var choice = HapticPreference.all.rawValue
    var body: some View {
        Form {
            Picker("Turn cues", selection: $choice) {
                ForEach(HapticPreference.allCases) { item in Text(item.label).tag(item.rawValue) }
            }
            Text("Left: short click. Right: direction pulse. At the turn, the pattern repeats.")
                .font(.inter(13))
            Button("Preview left") { walk.preview(.left) }
            Button("Preview right") { walk.preview(.right) }
            Text("Live progress comes from iPhone. Wrist-down cues require Workout permission.")
                .font(.inter(12)).foregroundStyle(Color.secondaryInk)
        }.navigationTitle("Haptics")
    }
}
