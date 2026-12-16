import SwiftData
import SwiftUI

struct BoardView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(sort: \Bubble.position, order: .reverse) private var bubbles: [Bubble]

    @State private var sheet: BoardSheet?
    @State private var storageError: String?

    private enum BoardSheet: Identifiable {
        case write, record, detail(Bubble)

        var id: String {
            switch self {
            case .write: "write"
            case .record: "record"
            case .detail(let bubble): bubble.id.uuidString
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                heading
                if bubbles.isEmpty {
                    emptyBoard
                } else {
                    bubbleGrid
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(red: 0.13, green: 0.10, blue: 0.19), Color(uiColor: .systemBackground)]
                    : [Color(red: 1, green: 0.97, blue: 0.93), Color(red: 0.95, green: 0.93, blue: 1)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { captureBar }
        .sheet(item: $sheet) { item in
            switch item {
            case .write:
                WriteBubbleView { thought in
                    try save(Bubble(position: nextPosition, text: thought))
                }
            case .record:
                RecordBubbleView { recording, duration in
                    try save(Bubble(position: nextPosition, recording: recording, duration: duration))
                }
            case .detail(let bubble):
                BubbleDetailView(bubble: bubble) {
                    modelContext.delete(bubble)
                    try commitChanges()
                }
            }
        }
        .alert("Couldn’t update your board", isPresented: Binding(
            get: { storageError != nil },
            set: { if !$0 { storageError = nil } }
        )) {
            Button("OK", role: .cancel) { storageError = nil }
        } message: {
            Text(storageError ?? "")
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            BubbleMark()
            Text("bubblebubble")
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .accessibilityAddTraits(.isHeader)

            if bubbles.count > 1 {
                Text("Drag a bubble onto another to swap them.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var emptyBoard: some View {
        VStack(spacing: 12) {
            ZStack {
                BubbleFill(colorIndex: 2)
                    .frame(width: 62, height: 62)
                    .offset(x: -72, y: 29)
                BubbleFill(colorIndex: 1)
                    .frame(width: 48, height: 48)
                    .offset(x: 76, y: -35)
                BubbleFill(colorIndex: 0)
                    .frame(width: 120, height: 120)
                    .overlay {
                        Image(systemName: "text.bubble")
                            .font(.system(size: 37, weight: .medium))
                            .foregroundStyle(BubbleFill.ink)
                    }
            }
            .frame(height: 154)
            .accessibilityHidden(true)

            Text("Make your first bubble")
                .font(.system(.title2, design: .rounded, weight: .bold))
            Text("Type a quick note or record a thought out loud.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 38)
    }

    private var bubbleGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top),
                            count: typeSize.isAccessibilitySize ? 1 : 2)

        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(bubbles) { bubble in
                Button {
                    sheet = .detail(bubble)
                } label: {
                    BubbleTile(bubble: bubble)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(bubble.text ?? "Voice bubble, \(bubble.durationLabel)")
                .accessibilityHint("Opens this bubble")
                .accessibilityActions {
                    if let index = bubbles.firstIndex(where: { $0.id == bubble.id }) {
                        if index > 0 {
                            Button("Move earlier") { swap(bubble, bubbles[index - 1]) }
                        }
                        if index + 1 < bubbles.count {
                            Button("Move later") { swap(bubble, bubbles[index + 1]) }
                        }
                    }
                }
                .draggable(bubble.id.uuidString)
                .dropDestination(for: String.self) { items, _ in
                    guard let id = items.first.flatMap(UUID.init(uuidString:)),
                          let source = bubbles.first(where: { $0.id == id }), source.id != bubble.id else {
                        return false
                    }
                    return swap(source, bubble)
                }
            }
        }
    }

    private var captureBar: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) { captureButtons }
            } else {
                HStack(spacing: 10) { captureButtons }
            }
        }
        .frame(maxWidth: 516)
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
    }

    @ViewBuilder
    private var captureButtons: some View {
        Button {
            sheet = .write
        } label: {
            Label("Type a thought", systemImage: "square.and.pencil")
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color(red: 0.33, green: 0.20, blue: 0.69))
        .buttonBorderShape(.capsule)

        Button {
            sheet = .record
        } label: {
            Label("Record", systemImage: "mic.fill")
                .frame(minHeight: 34)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
    }

    private var nextPosition: Int { (bubbles.first?.position ?? 0) + 1 }

    private func save(_ bubble: Bubble) throws {
        modelContext.insert(bubble)
        try commitChanges()
    }

    @discardableResult
    private func swap(_ first: Bubble, _ second: Bubble) -> Bool {
        let position = first.position
        first.position = second.position
        second.position = position
        do {
            try commitChanges()
            return true
        } catch {
            storageError = "The bubbles couldn’t be moved. Try again."
            return false
        }
    }

    private func commitChanges() throws {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }
}

private struct BubbleTile: View {
    let bubble: Bubble

    var body: some View {
        Circle()
            .fill(.clear)
            .overlay { BubbleFill(colorIndex: bubble.colorIndex) }
            .overlay {
                Group {
                    if let text = bubble.text {
                        Text(text)
                            .lineLimit(4)
                            .multilineTextAlignment(.center)
                    } else {
                        VStack(spacing: 5) {
                            Image(systemName: "waveform")
                                .font(.title2.weight(.semibold))
                            Text(bubble.durationLabel)
                                .monospacedDigit()
                        }
                    }
                }
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .minimumScaleFactor(0.65)
                .foregroundStyle(BubbleFill.ink)
                .padding(24)
            }
            .frame(maxWidth: 160)
            .aspectRatio(1, contentMode: .fit)
            .contentShape(Circle())
            .frame(maxWidth: .infinity)
    }
}

private struct BubbleFill: View {
    let colorIndex: Int
    static let ink = Color(red: 0.17, green: 0.12, blue: 0.26)

    private static let colors = [
        Color(red: 0.72, green: 0.63, blue: 0.98),
        Color(red: 0.99, green: 0.68, blue: 0.70),
        Color(red: 0.63, green: 0.85, blue: 0.74),
        Color(red: 0.98, green: 0.79, blue: 0.48),
        Color(red: 0.62, green: 0.79, blue: 0.98)
    ]

    var body: some View {
        let color = Self.colors.indices.contains(colorIndex) ? Self.colors[colorIndex] : Self.colors[0]
        Circle()
            .fill(RadialGradient(colors: [.white, color, color], center: .init(x: 0.28, y: 0.20),
                                 startRadius: 0, endRadius: 120))
            .overlay { Circle().strokeBorder(color.opacity(0.8), lineWidth: 1) }
            .shadow(color: Self.ink.opacity(0.12), radius: 8, x: 0, y: 5)
    }
}

private struct BubbleMark: View {
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Circle()
                .fill(Color(red: 0.83, green: 0.75, blue: 1))
                .frame(width: 20, height: 20)
                .offset(x: 16, y: -9)
            Circle()
                .fill(Color(red: 0.53, green: 0.36, blue: 0.92))
                .frame(width: 25, height: 25)
        }
        .frame(width: 38, height: 31, alignment: .bottomLeading)
        .accessibilityHidden(true)
    }
}
