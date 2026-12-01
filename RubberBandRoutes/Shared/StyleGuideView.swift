import SwiftUI

struct StyleGuideView: View {
    @State private var paused = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Hello styles").font(.inter(26, "ExtraBold"))
                Text("Rubber Band Routes").font(.inter(17, "SemiBold"))
                Text("Plan on your phone. Follow at a glance.").font(.inter(15))
                VStack(alignment: .leading, spacing: 12) {
                    swatch("Slack", detail: "Less than 20% over goal", color: .slack, icon: "checkmark.circle")
                    swatch("Taut", detail: "20% to 50% over goal", color: .taut, icon: "exclamationmark.circle")
                    swatch("Stretching", detail: "50% or more over goal", color: .stretch, icon: "arrow.up.right.circle")
                }
                Divider()
                Text("Example route card").font(.inter(15, "SemiBold"))
                VStack(alignment: .leading, spacing: 8) {
                    Text("1.5 mi loop").font(.inter(24, "Bold"))
                    Text("Penn Park · 15 minutes").font(.inter(13))
                    Label(paused ? "Paused" : "Turn left", systemImage: paused ? "pause.fill" : "arrow.turn.up.left")
                        .font(.inter(17, "SemiBold"))
                    Button(paused ? "Resume example" : "Pause example") { paused.toggle() }
                        .buttonStyle(.borderedProminent).tint(Color.ink).foregroundStyle(Color.canvas)
                }.padding().frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.sunken, in: RoundedRectangle(cornerRadius: 16))
                Text("Example data. This screen does not start a walk.")
                    .font(.inter(13)).foregroundStyle(Color.secondaryInk)
            }.padding()
        }.foregroundStyle(Color.ink).background(Color.canvas)
            .navigationTitle("Style guide")
    }

    private func swatch(_ title: String, detail: String, color: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(title, systemImage: icon).font(.inter(17, "SemiBold")).foregroundStyle(color)
            Text(detail).font(.inter(13)).foregroundStyle(Color.secondaryInk)
        }.accessibilityElement(children: .combine)
    }
}
