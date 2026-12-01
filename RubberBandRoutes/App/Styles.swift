import SwiftUI
import CoreText

@main
struct RubberBandRoutesApp: App {
    init() {
        for weight in ["Regular", "Medium", "SemiBold", "Bold", "ExtraBold"] {
            if let url = Bundle.main.url(forResource: "Inter-" + weight, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    var body: some Scene {
        WindowGroup { PhoneFlow().preferredColorScheme(.light) }
    }
}

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
    static let ink = Color(rgb: 0x16181D), secondaryInk = Color(rgb: 0x5F626B)
    static let canvas = Color(rgb: 0xF7F5F0), sunken = Color(rgb: 0xEEEBE4)
    static let slack = Color(rgb: 0x1FA971), taut = Color(rgb: 0xF2A20C), stretch = Color(rgb: 0xE5484D)
}

extension Font {
    static func inter(_ size: CGFloat, _ weight: String = "Regular") -> Font {
        .custom("Inter-" + weight, fixedSize: size)
    }
}

struct PillAction: View {
    let title: String
    var outlined = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.inter(17, "SemiBold")).frame(maxWidth: .infinity).frame(height: 52)
                .foregroundStyle(outlined ? Color.ink : .white)
                .background(outlined ? .white : Color.ink, in: Capsule())
                .overlay { if outlined { Capsule().strokeBorder(Color.ink, lineWidth: 1) } }
        }.buttonStyle(.plain)
    }
}

struct Goal {
    static let metersPerMile = 1609.344
    static let defaultSecondsPerMile = 570.0
    var timeMode = true
    var metric = false
    var meters = 15 * 60 / defaultSecondsPerMile * metersPerMile
    var secondsPerMile = defaultSecondsPerMile
    var minutes: Double { meters / Self.metersPerMile * secondsPerMile / 60 }
    var unit: String { metric ? "km" : "mi" }
    var metersPerUnit: Double { metric ? 1000 : Self.metersPerMile }
    func distance(_ meters: Double) -> String { String(format: "%.1f", meters / metersPerUnit) }
    var pace: String { Self.clock(secondsPerMile * metersPerUnit / Self.metersPerMile) }
    static func clock(_ seconds: Double) -> String {
        let value = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", value / 60, value % 60)
    }
}

struct SetupScreen: View {
    @Binding var goal: Goal
    let openMap: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    Text("Rubber Band Routes").font(.inter(22, "Bold")).tracking(-0.22).padding(.top, 18)
                    segments(["Distance", "Time"], selected: goal.timeMode ? 1 : 0, width: 234, height: 42) {
                        goal.timeMode = $0 == 1
                    }.padding(.top, 32)
                    VStack(spacing: 8) {
                        HStack {
                            step(false, label: "Decrease target") { adjust(-1) }
                            Spacer(minLength: 0)
                            Text(goal.timeMode ? String(Int(goal.minutes.rounded())) : goal.distance(goal.meters))
                                .font(.inter(96, "ExtraBold")).tracking(-3.84).minimumScaleFactor(0.65).lineLimit(1)
                            Spacer(minLength: 0)
                            step(true, label: "Increase target") { adjust(1) }
                        }
                        Text(goal.timeMode ? "minutes" : (goal.metric ? "kilometers" : "miles"))
                            .font(.inter(17, "SemiBold"))
                        segments(["mi", "km"], selected: goal.metric ? 1 : 0, width: 149, height: 36) {
                            goal.metric = $0 == 1
                        }.padding(.top, 9)
                    }
                    .padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: 226)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16)).padding(.top, 32)
                    HStack {
                        step(false, label: "Decrease pace") { adjustPace(-1) }
                        Spacer()
                        VStack(spacing: 3) {
                            Text(goal.pace).font(.inter(28, "SemiBold")).tracking(-0.56)
                            Text(goal.metric ? "pace per km" : "pace per mile").font(.inter(13,"Medium")).foregroundStyle(Color.secondaryInk)
                        }
                        Spacer()
                        step(true, label: "Increase pace") { adjustPace(1) }
                    }.padding(.horizontal, 12).frame(height: 84)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16)).padding(.top, 16)
                    Text(goal.timeMode ? "About \(goal.distance(goal.meters)) \(goal.unit) at your pace" : "About \(Int(goal.minutes.rounded())) min at your pace")
                        .font(.inter(15)).foregroundStyle(Color.secondaryInk).padding(.top, 16)
                }
            }.scrollBounceBehavior(.basedOnSize)
            PillAction(title: "Throw the band", action: openMap).padding(.vertical, 12)
        }.padding(.horizontal, 24).foregroundStyle(Color.ink).background(Color.canvas.ignoresSafeArea())
    }

    private func adjust(_ direction: Double) {
        if goal.timeMode {
            goal.meters = max(1, goal.minutes.rounded() + direction) * 60 / goal.secondsPerMile * Goal.metersPerMile
        } else {
            goal.meters = max(0.1, (goal.meters / goal.metersPerUnit * 10).rounded() / 10 + direction * 0.1) * goal.metersPerUnit
        }
    }

    private func adjustPace(_ direction: Double) {
        let duration = goal.minutes
        goal.secondsPerMile = max(60, goal.secondsPerMile + direction * 5 * Goal.metersPerMile / goal.metersPerUnit)
        if goal.timeMode { goal.meters = duration * 60 / goal.secondsPerMile * Goal.metersPerMile }
    }

    private func step(_ add: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: add ? "plus" : "minus").font(.system(size: 18, weight: .semibold))
                .frame(width: 52, height: 52).background(Color.sunken, in: Circle())
        }.buttonStyle(.plain).accessibilityLabel(label)
    }

    private func segments(_ labels: [String], selected: Int, width: CGFloat, height: CGFloat,
                          change: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 0) {
            ForEach(labels.indices, id: \.self) { i in
                Button { change(i) } label: {
                    Text(labels[i]).font(.inter(15, i == selected ? "SemiBold" : "Regular"))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(i == selected ? Color.white : .clear, in: Capsule())
                }.buttonStyle(.plain).accessibilityAddTraits(i == selected ? .isSelected : [])
            }
        }.padding(4).frame(width: width, height: height).background(Color.sunken, in: Capsule())
    }
}
