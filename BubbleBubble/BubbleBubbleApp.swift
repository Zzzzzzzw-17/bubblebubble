import SwiftData
import SwiftUI

@main
struct BubbleBubbleApp: App {
    @State private var container = try? ModelContainer(
        for: Bubble.self,
        configurations: ModelConfiguration(cloudKitDatabase: .none)
    )

    var body: some Scene {
        WindowGroup {
            if let container {
                BoardView()
                    .modelContainer(container)
            } else {
                ContentUnavailableView {
                    Label("Couldn’t open your bubbles", systemImage: "exclamationmark.circle")
                } description: {
                    Text("Your on-device storage couldn’t be opened.")
                } actions: {
                    Button("Try again") {
                        container = try? ModelContainer(
                            for: Bubble.self,
                            configurations: ModelConfiguration(cloudKitDatabase: .none)
                        )
                    }
                }
            }
        }
    }
}
