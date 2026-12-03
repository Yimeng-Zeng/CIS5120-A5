import SwiftUI

struct PhoneFlow: View {
    @StateObject private var link = CompanionLink()
    @State private var goal = Goal()
    @State private var planning = ProcessInfo.processInfo.arguments.contains("--capture-map")
    var body: some View {
        if planning {
            CampusMapScreen(goal: goal, back: { planning = false }, link: link)
        } else {
            SetupScreen(goal: $goal) { planning = true }
                .onAppear { link.publishRoute(nil) }
                .onChange(of: goal.readyState, initial: true) { _, state in link.publish(state) }
        }
    }
}

extension Goal {
    var readyState: WristState {
        WristState(mode: .ready, amount: "", detail: "\(distance(meters)) \(unit) loop")
    }
}
