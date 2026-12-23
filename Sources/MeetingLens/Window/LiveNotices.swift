import SwiftUI

/// What stands in the way of a complete transcript, and what to do about it.
struct LiveNotices: View {
    let model: AppModel

    private var recorder: Recorder { model.recorder }

    var body: some View {
        VStack(spacing: 8) {
            if case .failed(let error) = recorder.state { failure(error) }
            if recorder.cannotHearOthers { cannotHearOthers }
            if let trouble = recorder.troubles[.you] {
                Notice(text: "\(trouble) MeetingLens keeps trying and goes on with the other people.")
            }
            if let trouble = recorder.troubles[.others] {
                Notice(text: trouble) { settingsButton(SettingsPage.systemAudio) }
            }
            if let trouble = recorder.speechTrouble {
                Notice(text: "Writing down speech stopped for a moment and starts again by itself. \(trouble)")
            }
            if case .failed(let reason) = recorder.speech { Notice(text: reason) }
        }
    }

    private var cannotHearOthers: some View {
        Notice(symbol: "speaker.slash.fill", text: "Can't hear the other people. Allow MeetingLens to record system audio in System Settings, or go on if everybody is in the room with you.") {
            settingsButton(SettingsPage.systemAudio)
            Button("Everybody is here") { recorder.stopWatchingForSilence() }
        }
    }

    @ViewBuilder private func failure(_ error: RecordingError) -> some View {
        switch error {
        case .microphoneRefused:
            Notice(symbol: "mic.slash.fill", text: "MeetingLens may not use the microphone, so it cannot write down what you say. Allow it in System Settings, or go on with the other people only.") {
                settingsButton(SettingsPage.microphone)
                onlyOthers
            }
        case .noMicrophone:
            Notice(symbol: "mic.slash.fill", text: "No microphone is connected. Connect one, or go on with the other people only.") { onlyOthers }
        case .cannotHearMac:
            Notice(symbol: "speaker.slash.fill", text: error.localizedDescription) { settingsButton(SettingsPage.systemAudio) }
        }
    }

    private var onlyOthers: some View {
        Button("Record the others only") {
            recorder.dismissFailure()
            model.startRecording([.others])
        }
    }

    private func settingsButton(_ page: URL) -> some View {
        Button("Open System Settings") { NSWorkspace.shared.open(page) }
    }
}
