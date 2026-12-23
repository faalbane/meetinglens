import SwiftUI

/// Start, or the time, both levels, Pause and Stop.
struct ControlBar: View {
    let model: AppModel

    private var recorder: Recorder { model.recorder }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                switch recorder.state {
                case .idle, .failed: ready
                case .preparing: preparing
                case .recording, .paused: running
                case .finishing: finishing
                }
            }
            .padding(.leading, recorder.state == .idle ? 8 : 18)
            .padding(.trailing, 10)
            .frame(height: 52)
            .controlSize(.large)
            .glassEffect(.regular, in: .capsule)
            Text(explanation).font(.caption).foregroundStyle(Color.softText).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
    }

    private var explanation: String {
        switch recorder.state {
        case .idle, .preparing, .failed: "Speech becomes text on this Mac. The sound is never saved."
        case .recording, .paused: "You can close this window. The recording goes on."
        case .finishing:
            if case .failed = recorder.speech { "The speech model is missing. Wait for it, or finish without the words that are not written down yet." } else { "The last words are being written down." }
        }
    }

    @ViewBuilder private var ready: some View {
        Button { model.startRecording() } label: {
            Label("Start", systemImage: "record.circle").font(.headline).padding(.horizontal, 8).frame(height: 24)
        }
        .buttonStyle(.glassProminent)
        .keyboardShortcut("r", modifiers: [.command, .shift])
        .help("Start recording")
        Group {
            LanguagePicker(model: model)
            MicrophonePicker(model: model)
        }
        .labelsHidden()
        .fixedSize()
        .controlSize(.regular)
    }

    @ViewBuilder private var preparing: some View {
        waiting("Getting ready")
        Button("Cancel") { model.stopRecording() }.modifier(Quiet())
    }

    @ViewBuilder private var running: some View {
        HStack(spacing: 8) {
            Circle().fill(recorder.state == .paused ? Color.softText : Color.live).frame(width: 9, height: 9)
                .accessibilityElement().accessibilityLabel(recorder.state == .paused ? "Paused" : "Recording")
            RecordingTime(model: model) { Text($0).font(.system(size: 16, weight: .semibold).monospacedDigit()) }
        }
        .accessibilityElement(children: .combine)
        Divider().frame(height: 22)
        ForEach(Speaker.allCases, id: \.self) { LevelMeter(model: model, speaker: $0) }
        Divider().frame(height: 22)
        Button { model.togglePause() } label: {
            Label(recorder.state == .paused ? "Resume" : "Pause", systemImage: recorder.state == .paused ? "play.fill" : "pause.fill").frame(height: 20)
        }
        .modifier(Quiet())
        Button { model.stopRecording() } label: {
            Label("Stop", systemImage: "stop.fill").frame(height: 20)
        }
        .buttonStyle(.glassProminent)
        .tint(.stop)
    }

    @ViewBuilder private var finishing: some View {
        waiting("Finishing")
        if recorder.speech != .ready { Button("Finish now") { recorder.stopWaiting() }.modifier(Quiet()) }
    }

    @ViewBuilder private func waiting(_ text: String) -> some View {
        ProgressView().controlSize(.small)
        Text(text).font(.headline).padding(.trailing, 8)
    }
}

/// How long the recording is. It counts on only while somebody can see it.
struct RecordingTime<Content: View>: View {
    let model: AppModel
    @ViewBuilder let content: (String) -> Content

    var body: some View {
        if model.isWindowVisible, model.recorder.state == .recording {
            TimelineView(.periodic(from: .now, by: 1)) { _ in now }
        } else {
            now
        }
    }

    private var now: Content { content(model.recorder.clock.elapsed.timecode) }
}

/// A button next to the one that matters.
private struct Quiet: ViewModifier {
    func body(content: Content) -> some View {
        content.buttonStyle(.bordered).buttonBorderShape(.capsule).tint(nil)
    }
}

/// Five small bars that show how loud one side is.
struct LevelMeter: View {
    private static let heights: [CGFloat] = [8, 13, 18, 13, 8]

    let model: AppModel
    let speaker: Speaker

    var body: some View {
        let level = model.isWindowVisible ? model.recorder.levels[speaker] ?? .silence : .silence
        HStack(spacing: 7) {
            HStack(spacing: 2.5) {
                ForEach(Self.heights.indices, id: \.self) { index in
                    Capsule()
                        .fill(Color.of(speaker).opacity(level.loudness > 0.02 ? 1 : 0.35))
                        .frame(width: 3, height: max(4, Self.heights[index] * CGFloat(min(level.loudness * 1.5, 1))))
                }
            }
            .frame(height: 20)
            Text(speaker.name).font(.callout.weight(.medium)).foregroundStyle(Color.of(speaker))
        }
        .accessibilityElement()
        .accessibilityLabel(speaker.name)
        .accessibilityValue(level.loudness > 0.02 ? "Speaking" : "Quiet")
    }
}

struct LanguagePicker: View {
    let model: AppModel

    var body: some View {
        @Bindable var settings = model.settings
        Picker("Language", selection: $settings.language) {
            ForEach(model.languages) { Text($0.name).tag($0.id) }
        }
        .help("The language that is spoken")
    }
}

struct MicrophonePicker: View {
    let model: AppModel

    var body: some View {
        @Bindable var settings = model.settings
        Picker("Microphone", selection: $settings.microphone) {
            Text("Mac's microphone").tag(String?.none)
            if !model.microphones.isEmpty { Divider() }
            ForEach(model.microphones) { Text($0.name).tag(String?.some($0.id)) }
        }
        .help("The microphone for what you say")
        .onAppear(perform: model.refreshMicrophones)
    }
}
