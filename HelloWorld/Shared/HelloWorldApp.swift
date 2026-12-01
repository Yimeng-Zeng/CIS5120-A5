import CoreText
import SwiftUI

@main
struct HelloWorldApp: App {
    init() {
        // Register the same bundled font on iOS and watchOS before rendering.
        guard let fontURL = Bundle.main.url(forResource: "Inter-ExtraBold", withExtension: "ttf") else {
            preconditionFailure("Inter Extra Bold is missing from the app bundle.")
        }
        precondition(CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil),
                     "Unable to register Inter Extra Bold.")
    }

    var body: some Scene {
        WindowGroup {
            Text(verbatim: "Hello World")
                .font(.custom("Inter-ExtraBold", fixedSize: 24))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white.ignoresSafeArea())
        }
    }
}
