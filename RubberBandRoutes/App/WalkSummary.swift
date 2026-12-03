import MapKit
import SwiftUI

struct WalkSummary: Identifiable {
    let id = UUID()
    let goal: Goal
    let meters: Double
    let seconds: Double
    let tracks: [[CLLocationCoordinate2D]]
}

struct WalkSummaryScreen: View {
    let summary: WalkSummary
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Loop complete").font(.inter(30, "ExtraBold"))
                    Text("\(summary.goal.distance(summary.meters)) \(summary.goal.unit)").font(.inter(40, "Bold"))
                    LabeledContent("Active time", value: Goal.clock(summary.seconds))
                    LabeledContent("Average pace /" + summary.goal.unit,
                                   value: summary.meters >= 10 ? Goal.clock(summary.seconds * summary.goal.metersPerUnit / summary.meters) : "—")
                    LabeledContent("Original goal", value: "\(summary.goal.distance(summary.goal.meters)) \(summary.goal.unit)")
                    let delta = summary.meters - summary.goal.meters
                    Text("\(summary.goal.distance(abs(delta))) \(summary.goal.unit) \(delta >= 0 ? "over" : "under") your goal")
                        .foregroundStyle(Color.secondaryInk)
                    if summary.tracks.contains(where: { $0.count >= 2 }) {
                        Map {
                            ForEach(Array(summary.tracks.enumerated()), id: \.offset) { _, track in
                                MapPolyline(coordinates: track).stroke(Color.slack, lineWidth: 4)
                            }
                        }.frame(height: 260).clipShape(RoundedRectangle(cornerRadius: 16))
                            .accessibilityLabel("Map of your recorded walk")
                    } else {
                        Text("Not enough GPS points to draw a trace.").foregroundStyle(Color.secondaryInk)
                    }
                    Text("Summary is available until you close this screen. Walk history is not saved.")
                        .font(.inter(13)).foregroundStyle(Color.secondaryInk)
                    PillAction(title: "Done") { dismiss() }
                }.font(.inter(17)).padding(24)
            }.background(Color.canvas).foregroundStyle(Color.ink)
                .navigationTitle("Walk summary")
        }
    }
}
