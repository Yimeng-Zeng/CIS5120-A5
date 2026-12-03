import CoreText
import SwiftUI

@main
struct HelloWorldApp: App {
    init() {
        registerInter()
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if ProcessInfo.processInfo.arguments.contains("--show-styles") {
                    StyleGuideView()
                } else {
                VStack(spacing: 20) {
                    Text(verbatim: "Hello World").font(.inter(24, "ExtraBold"))
                    NavigationLink("Hello styles") { StyleGuideView() }
                        .buttonStyle(.bordered)
                }.foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.canvas.ignoresSafeArea())
                }
            }
        }
    }
}
