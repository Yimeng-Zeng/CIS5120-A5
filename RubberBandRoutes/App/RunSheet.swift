import SwiftUI

struct RunSheet: View {
    let goal: Goal
    let meters: Double
    let elapsed: Double
    let paused: Bool
    let status: String
    let detail: String
    let color: Color
    let pendingStretch: Bool
    let togglePause: () -> Void
    let undo: () -> Void
    let keep: () -> Void
    let finish: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(Color.sunken).frame(width: 36,height: 5).padding(.top,8)
            HStack {
                Capsule().fill(color).frame(width: 20,height: 6)
                Text(status).font(.inter(15,"SemiBold"))
                Spacer()
                Text(detail).font(.inter(13,"Medium")).foregroundStyle(Color.secondaryInk)
            }.padding(.horizontal,16).frame(minHeight:48).background(Color.canvas, in: Capsule()).padding(.top,14)
            HStack(spacing: 0) {
                stat(goal.distance(meters), goal.metric ? "Kilometers" : "Miles", .leading)
                stat(Goal.clock(elapsed), paused ? "Time · paused" : "Time", .center)
                stat(meters >= 10 ? Goal.clock(elapsed * goal.metersPerUnit / meters) : "—", "Pace /" + goal.unit, .trailing)
            }.padding(.top,16)
            if pendingStretch {
                HStack(spacing:12) {
                    PillAction(title:"Undo",outlined:true,action:undo)
                    PillAction(title:"Keep",action:keep)
                }.padding(.top,24)
            } else {
                HStack(spacing: 12) {
                    PillAction(title:paused ? "Resume" : "Pause",action:togglePause)
                    PillAction(title:"Finish",outlined:true,action:finish)
                }.padding(.top,24)
            }
        }.padding(.horizontal,24).padding(.bottom,12).foregroundStyle(Color.ink)
        .background(.white,in:UnevenRoundedRectangle(topLeadingRadius:24,topTrailingRadius:24))
    }
    private func stat(_ value: String, _ label: String, _ alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(value).font(.inter(28,"SemiBold")).tracking(-0.56).lineLimit(1).minimumScaleFactor(0.65)
            Text(label).font(.inter(13,"Medium")).foregroundStyle(Color.secondaryInk)
        }.frame(maxWidth:.infinity,alignment:Alignment(horizontal:alignment,vertical:.center))
    }
}
