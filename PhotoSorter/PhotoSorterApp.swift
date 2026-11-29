import SwiftUI

@main
struct PhotoSorterApp: App {
    @StateObject private var store = SortingStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
