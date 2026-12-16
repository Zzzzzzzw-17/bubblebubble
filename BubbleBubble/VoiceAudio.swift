import AVFoundation
import Combine
import Foundation

@MainActor
final class VoiceCapture: NSObject, ObservableObject, AVAudioRecorderDelegate {
    struct Clip {
        let data: Data
        let duration: TimeInterval
    }

    enum Phase {
        case ready, requesting, recording(Date), review(Clip), permissionDenied, failed(String)
    }

    @Published private(set) var phase: Phase = .ready
    private var recorder: AVAudioRecorder?

    func start() async {
        switch phase {
        case .ready, .permissionDenied, .failed: break
        case .requesting, .recording, .review: return
        }
        phase = .requesting
        let allowed = await AVAudioApplication.requestRecordPermission()
        guard case .requesting = phase, !Task.isCancelled else { return }
        guard allowed else {
            phase = .permissionDenied
            return
        }

        let session = AVAudioSession.sharedInstance()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).m4a")
        do {
            try session.setCategory(.record, mode: .default)
            try session.setActive(true)
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 64_000
            ]
            let newRecorder = try AVAudioRecorder(url: url, settings: settings)
            newRecorder.delegate = self
            guard newRecorder.record() else { throw AudioError.couldNotStart }
            recorder = newRecorder
            phase = .recording(.now)
        } catch {
            try? FileManager.default.removeItem(at: url)
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            phase = .failed("The microphone couldn’t start. Try again.")
        }
    }

    func stop() {
        guard let recorder else { return }
        recorder.stop()
        finish(recorderID: ObjectIdentifier(recorder), success: true)
    }

    func discard() {
        if let recorder {
            self.recorder = nil
            recorder.delegate = nil
            recorder.stop()
            try? FileManager.default.removeItem(at: recorder.url)
            releaseAudioSession()
        }
        phase = .ready
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        let id = ObjectIdentifier(recorder)
        Task { @MainActor in finish(recorderID: id, success: flag) }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: (any Error)?) {
        let id = ObjectIdentifier(recorder)
        Task { @MainActor in finish(recorderID: id, success: false) }
    }

    private func finish(recorderID: ObjectIdentifier, success: Bool) {
        guard let recorder, ObjectIdentifier(recorder) == recorderID else { return }
        self.recorder = nil
        recorder.delegate = nil
        if recorder.isRecording { recorder.stop() }
        releaseAudioSession()
        defer { try? FileManager.default.removeItem(at: recorder.url) }

        guard success,
              let data = try? Data(contentsOf: recorder.url),
              let duration = try? AVAudioPlayer(data: data).duration,
              duration > 0 else {
            phase = .failed("The recording couldn’t be captured. Try again.")
            return
        }
        phase = .review(Clip(data: data, duration: duration))
    }
}

@MainActor
final class VoicePlayback: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var isPlaying = false
    private var player: AVAudioPlayer?

    func toggle(data: Data) throws {
        if isPlaying {
            stop()
            return
        }

        let newPlayer = try AVAudioPlayer(data: data)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        newPlayer.delegate = self
        guard newPlayer.play() else {
            releaseAudioSession()
            throw AudioError.couldNotStart
        }
        player = newPlayer
        isPlaying = true
    }

    func stop() {
        guard let player else { return }
        self.player = nil
        player.delegate = nil
        player.stop()
        isPlaying = false
        releaseAudioSession()
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in
            if let player = self.player, ObjectIdentifier(player) == id { stop() }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?) {
        audioPlayerDidFinishPlaying(player, successfully: false)
    }
}

private enum AudioError: Error {
    case couldNotStart
}

private func releaseAudioSession() {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
}
