import Foundation
import SwiftData

@Model
final class Bubble {
    var id: UUID
    var createdAt: Date
    var position: Int
    var colorIndex: Int
    var text: String?
    @Attribute(.externalStorage) var recording: Data?
    var duration: TimeInterval

    init(position: Int, text: String? = nil, recording: Data? = nil, duration: TimeInterval = 0) {
        id = UUID()
        createdAt = .now
        self.position = position
        colorIndex = Int.random(in: 0..<5)
        self.text = text
        self.recording = recording
        self.duration = duration
    }

    var durationLabel: String {
        Duration.seconds(duration).formatted(.time(pattern: .minuteSecond))
    }
}
