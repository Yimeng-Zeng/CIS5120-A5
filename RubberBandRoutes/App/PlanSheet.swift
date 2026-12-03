import SwiftUI

struct PlannedStop: Identifiable {
    var id: String { place.id }
    let place: CampusPlace
    let metersFromStart: Double?
}

struct PlanSheet: View {
    let goal: Goal
    let length: Double
    let locationHint: String?
    let stops: [PlannedStop]
    let busy: Bool
    let canStart: Bool
    let error: String?
    let start: () -> Void
    let retry: () -> Void
    let remove: (CampusPlace) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(Color.sunken).frame(width: 36, height: 5).frame(maxWidth: .infinity).padding(.top, 8)
            HStack {
                Text("\(goal.distance(length)) \(goal.unit) loop").font(.inter(17, "SemiBold"))
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                Text(stops.isEmpty ? "No stops pinned" : "\(stops.count) \(stops.count == 1 ? "stop" : "stops") pinned")
                    .font(.inter(13,"Medium")).foregroundStyle(Color.secondaryInk)
            }.padding(.top, 12)
            Text(locationHint ?? (stops.isEmpty ? "Tap a place or double-tap the map to add a stop" : "Drag to reshape · Double-tap to pin"))
                .font(.inter(13)).foregroundStyle(Color.secondaryInk).padding(.top, 4)
            if !busy && abs(length - goal.meters) > goal.meters * 0.10 {
                Text("Closest available loop: \(goal.distance(abs(length - goal.meters))) \(goal.unit) \(length > goal.meters ? "above" : "below") your goal. Try removing a stop or changing your goal.")
                    .font(.inter(13)).foregroundStyle(Color.secondaryInk).padding(.top, 6)
            }
            if !stops.isEmpty {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(stops) { stop in
                            HStack(spacing: 12) {
                                Circle().strokeBorder(Color.ink, lineWidth: 2).frame(width: 14,height: 14)
                                Text(stop.place.name).font(.inter(15,"SemiBold")).accessibilityIdentifier("pinned-" + stop.place.name)
                                Spacer()
                                if let meters = stop.metersFromStart {
                                    Text("\(goal.distance(meters)) \(goal.unit)").font(.inter(13)).foregroundStyle(Color.secondaryInk)
                                }
                                Button { remove(stop.place) } label: {
                                    Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                                }.accessibilityLabel("Remove " + stop.place.name)
                            }.frame(minHeight: 44)
                            .accessibilityAction(named: "Remove stop") { remove(stop.place) }
                            Divider()
                        }
                    }
                }.frame(height: min(144, CGFloat(stops.count) * 48)).padding(.top, 12)
            }
            if let error {
                HStack {
                    Text(error).font(.inter(13)).foregroundStyle(Color.secondaryInk)
                    Spacer()
                    Button("Retry", action: retry).font(.inter(13,"SemiBold"))
                }.padding(.top, 8)
            }
            PillAction(title: "Start run", action: start).disabled(!canStart || busy || error != nil)
                .opacity(!canStart || busy || error != nil ? 0.5 : 1).padding(.top, stops.isEmpty ? 16 : 12).padding(.bottom, 12)
        }.padding(.horizontal, 24).frame(maxWidth: .infinity)
        .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
        .foregroundStyle(Color.ink)
    }
}
