import SwiftUI

/// The transcript while it is being written. Words that may still change are grey.
struct LiveTranscriptView: View {
    let model: AppModel
    let language: String
    /// What the recorder has written down. It is not brought up to date while nobody can see it.
    @State private var transcript = LiveTranscript()
    @State private var position = ScrollPosition(edge: .bottom)
    /// Follows the talk until someone scrolls up to read.
    @State private var isFollowing = true

    private var recorder: Recorder { model.recorder }

    var body: some View {
        VStack(spacing: 0) {
            header
            talk
        }
        .background(Color.card, in: .rect(cornerRadius: 16))
        .clipShape(.rect(cornerRadius: 16))
    }

    private var talk: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                let speaking = transcript.speaking
                if transcript.segments.isEmpty, speaking.isEmpty { waiting }
                FinalTurns(segments: transcript.segments)
                ForEach(speaking, id: \.speaker) {
                    TurnView(speaker: $0.speaker, time: $0.start, text: $0.text, isFinal: false)
                }
            }
            .padding([.horizontal, .bottom], 16)
            .padding(.top, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollPosition($position)
        .scrollIndicators(isFollowing ? .never : .automatic)
        .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height - $0.visibleRect.maxY < 60 } action: { _, isAtEnd in isFollowing = isAtEnd }
        .onChange(of: model.isWindowVisible ? recorder.transcript : nil, initial: true) { _, new in
            guard let new else { return }
            transcript = new
            if isFollowing { position.scrollTo(edge: .bottom) }
        }
        .overlay(alignment: .top) {
            // Lines fade out under the header instead of being cut.
            LinearGradient(colors: [.card, .card.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 8).allowsHitTesting(false)
        }
        .overlay(alignment: .bottom) {
            if !isFollowing {
                Button("Jump to the end", systemImage: "arrow.down") { position.scrollTo(edge: .bottom) }
                    .buttonStyle(.glass)
                    .padding(12)
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Transcript").font(.headline)
            Spacer()
            switch recorder.speech {
            case .loading: ProgressView().controlSize(.small).help("The speech model is being loaded")
            case .downloading(let share): Text(share, format: .percent.precision(.fractionLength(0))).font(.caption.monospacedDigit()).foregroundStyle(Color.softText)
            case .ready, .failed: EmptyView()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @ViewBuilder private var waiting: some View {
        switch recorder.speech {
        case .loading: hint("Getting ready. Nothing is lost: what is said now appears in a moment.")
        case .downloading(let share):
            VStack(alignment: .leading, spacing: 10) {
                hint("The speech model for \(language) is being downloaded from Apple. This happens once. Nothing is lost: what is said now appears afterwards.")
                ProgressView(value: share)
            }
        case .ready: hint("Listening. The first words appear when someone speaks.")
        case .failed: hint("Nothing can be written down yet.")
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
    }
}

/// Apart from what is being said, which changes many times a second.
private struct FinalTurns: View {
    let segments: [Segment]

    var body: some View {
        ForEach(Turn.turns(in: segments)) { TurnView(speaker: $0.speaker, time: $0.start, text: $0.text) }
    }
}

/// What one side said in one go.
struct TurnView: View {
    let speaker: Speaker
    let time: TimeInterval
    let text: String
    var isFinal = true
    var size: CGFloat = 13.5

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(speaker.name).fontWeight(.semibold).foregroundStyle(Color.of(speaker))
                Text(time.timecode).monospacedDigit().foregroundStyle(Color.softText)
            }
            .font(.caption)
            Text(text)
                .font(.system(size: size))
                .lineSpacing(3)
                .foregroundStyle(isFinal ? AnyShapeStyle(.primary) : AnyShapeStyle(Color.softText))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
