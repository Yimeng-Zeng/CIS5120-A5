import SwiftUI
import WatchKit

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
    var body: some View {
        WristFace(link: walk.link)
            .alert("Wrist-down cues", isPresented: Binding(get: { walk.workoutIssue != nil },
                                                          set: { if !$0 { walk.workoutIssue = nil } })) {
                Button("OK") { walk.workoutIssue = nil }
            } message: { Text(walk.workoutIssue ?? "") }
    }
}

private struct WristFace: View {
    @ObservedObject var link: CompanionLink

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            if let state = link.update?.state {
                VStack(spacing: 6) {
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
                }.lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 12)
            } else {
                Text("Open Rubber Band Routes on iPhone").font(.inter(15, "Medium"))
                    .multilineTextAlignment(.center).padding(12)
            }
        }
        .foregroundStyle(Color.ink)
        .toolbar(.hidden, for: .automatic)

    }

    private func label(_ state: WristState) -> String {
        switch state.mode {
        case .ready: return "Ready"
        case .paused: return "Paused"
        case .proposal: return "Stretching"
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
                .foregroundStyle(choice == .undo ? Color.ink : .white)
                .background(choice == .undo ? .white : Color.ink, in: Capsule())
                .overlay { Capsule().strokeBorder(Color.ink, lineWidth: 1) }
        }.buttonStyle(.plain)
    }
}
