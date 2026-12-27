import SwiftUI

@main
struct PreDosInspectieGlassesApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .onOpenURL { url in
                    Task { await model.handleOpenURL(url) }
                }
        }
    }
}
