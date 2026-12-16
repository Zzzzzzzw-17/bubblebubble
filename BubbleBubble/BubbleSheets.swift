import AVFoundation
import SwiftUI
import UIKit

struct WriteBubbleView: View {
    let save: (String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @FocusState private var isWriting: Bool
    @State private var draft = ""
    @State private var saveFailed = false

    private var thought: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                TextField("What’s on your mind?", text: $draft, axis: .vertical)
                    .font(.title3)
                    .lineLimit(5...12)
                    .focused($isWriting)
                    .padding(18)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                    .padding(20)
            }
            .navigationTitle("New bubble")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try save(thought)
                            dismiss()
                        } catch {
                            saveFailed = true
                        }
                    }
                    .disabled(thought.isEmpty)
                }
            }
            .onAppear { isWriting = true }
            .alert("Couldn’t save your bubble", isPresented: $saveFailed) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Your draft is still here. Try saving again.")
            }
        }
        .interactiveDismissDisabled(!thought.isEmpty)
    }
}

struct RecordBubbleView: View {
    let save: (Data, TimeInterval) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var capture = VoiceCapture()
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "waveform")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(.indigo)
                        .accessibilityHidden(true)
                    captureControls
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(24)
                .padding(.top, 40)
            }
            .navigationTitle("Voice bubble")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard", role: .destructive) {
                        capture.discard()
                        dismiss()
                    }
                }
                if case .review(let clip) = capture.phase {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            do {
                                try save(clip.data, clip.duration)
                                dismiss()
                            } catch {
                                saveFailed = true
                            }
                        }
                    }
                }
            }
            .task { await capture.start() }
            .onDisappear { capture.discard() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { capture.stop() }
            }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { event in
                if event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
                    capture.stop()
                }
            }
            .alert("Couldn’t save your recording", isPresented: $saveFailed) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Your recording is still here. Try saving again.")
            }
        }
        .interactiveDismissDisabled()
    }

    @ViewBuilder
    private var captureControls: some View {
        switch capture.phase {
        case .ready, .requesting:
            ProgressView("Opening microphone…")
        case .recording(let start):
            Label("Recording", systemImage: "circle.fill")
                .foregroundStyle(.red)
                .font(.headline)
            Text(start, style: .timer)
                .font(.title2.monospacedDigit())
            Button {
                capture.stop()
            } label: {
                Label("Stop recording", systemImage: "stop.fill")
            }
            .buttonStyle(.borderedProminent)
        case .review(let clip):
            Text("Ready to save")
                .font(.title2.bold())
            AudioPlaybackButton(data: clip.data)
        case .permissionDenied:
            Text("Allow microphone access in Settings to record a voice bubble.")
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
            retryButton
        case .failed(let message):
            Text(message)
            retryButton
        }
    }

    private var retryButton: some View {
        Button("Try again") { Task { await capture.start() } }
            .buttonStyle(.bordered)
    }
}

struct BubbleDetailView: View {
    let bubble: Bubble
    let delete: () throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var confirmingDelete = false
    @State private var deleteFailed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(bubble.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if let text = bubble.text {
                        Text(text)
                            .font(.title3)
                            .textSelection(.enabled)
                    } else if let recording = bubble.recording {
                        AudioPlaybackButton(data: recording)
                    } else {
                        Text("This recording couldn’t be opened.")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .navigationTitle(bubble.text == nil ? "Voice bubble" : "Thought bubble")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Delete bubble", systemImage: "trash", role: .destructive) {
                        confirmingDelete = true
                    }
                }
            }
            .confirmationDialog("Delete this bubble?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete bubble", role: .destructive) {
                    do {
                        try delete()
                        dismiss()
                    } catch {
                        deleteFailed = true
                    }
                }
            }
            .alert("Couldn’t delete this bubble", isPresented: $deleteFailed) {
                Button("OK", role: .cancel) { }
            }
        }
    }
}

private struct AudioPlaybackButton: View {
    let data: Data

    @StateObject private var playback = VoicePlayback()
    @Environment(\.scenePhase) private var scenePhase
    @State private var playbackFailed = false

    var body: some View {
        Button {
            do {
                try playback.toggle(data: data)
            } catch {
                playbackFailed = true
            }
        } label: {
            Label(playback.isPlaying ? "Stop playback" : "Play recording",
                  systemImage: playback.isPlaying ? "stop.fill" : "play.fill")
        }
        .buttonStyle(.borderedProminent)
        .onDisappear { playback.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { playback.stop() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { event in
            if event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
                playback.stop()
            }
        }
        .alert("Couldn’t play this recording", isPresented: $playbackFailed) {
            Button("OK", role: .cancel) { }
        }
    }
}
