import SwiftUI
import CoreText

func registerInter() {
    for weight in ["Regular", "Medium", "SemiBold", "Bold", "ExtraBold"] {
        if let url = Bundle.main.url(forResource: "Inter-" + weight, withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
    #if os(watchOS)
    // watchOS chrome uses light text. Dark surfaces preserve its clock/back contrast.
    static let ink = Color.white, secondaryInk = Color(rgb: 0xB8BDC6)
    static let canvas = Color.black, sunken = Color(rgb: 0x24262C)
    #else
    static let ink = Color(rgb: 0x16181D), secondaryInk = Color(rgb: 0x5F626B)
    static let canvas = Color(rgb: 0xF7F5F0), sunken = Color(rgb: 0xEEEBE4)
    #endif
    static let slack = Color(rgb: 0x1FA971), taut = Color(rgb: 0xF2A20C), stretch = Color(rgb: 0xE5484D)
}

extension Font {
    static func inter(_ size: CGFloat, _ weight: String = "Regular") -> Font {
        .custom("Inter-" + weight, size: size, relativeTo: .body)
    }
}
