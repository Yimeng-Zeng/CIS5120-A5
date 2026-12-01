import SwiftUI

struct PhoneFlow: View {
    @State private var goal = Goal()
    @State private var planning = false
    var body: some View {
        if planning {
            CampusMapScreen(goal: goal) { planning = false }
        } else {
            SetupScreen(goal: $goal) { planning = true }
        }
    }
}
