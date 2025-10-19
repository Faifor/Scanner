
import SwiftUI

@main
struct ScannerApp: App {
    let store = CoreDataStore.shared

    var body: some Scene {
        WindowGroup {
            TabView {
                CodesListView()
                    .tabItem {
                        Label("История", systemImage: "clock")
                    }
                NavigationStack {
                    ScannerView()
                }
                .tabItem {
                    Label("Сканер", systemImage: "camera.viewfinder")
                }
            }
            .environment(\.managedObjectContext, store.context)
        }
    }
}
