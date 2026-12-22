import SwiftUI

@main
struct KasaApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack {
                Color.black.ignoresSafeArea()
                KasaWebView()
                    .ignoresSafeArea()
            }
            .preferredColorScheme(.dark)
        }
    }
}
