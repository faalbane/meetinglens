import SwiftUI

/// Every word of a finished meeting.
struct TranscriptPage: View {
    @Bindable var model: AppModel
    let meeting: Meeting
    /// The paragraph that was asked for, shown for a moment.
    @State private var shown: Turn.ID?

    var body: some View {
        let turns = Turn.turns(in: meeting.segments)
        ScrollViewReader { reader in
            ScrollView {
                Column {
                    MeetingHeader(model: model, meeting: meeting)
                    if turns.isEmpty { Text("Nobody spoke while this was recorded.").foregroundStyle(Color.softText) }
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(turns) { turn in
                            TurnView(speaker: turn.speaker, time: turn.start, text: turn.text, size: 14.5)
                                .padding(.vertical, 6)
                                .padding(.horizontal, 12)
                                .background(Color.you.opacity(shown == turn.id ? 0.14 : 0), in: .rect(cornerRadius: 10))
                                .padding(.horizontal, -12)
                                .id(turn.id)
                        }
                    }
                }
            }
            .task(id: model.moment) { await showMoment(in: turns, with: reader) }
        }
    }

    private func showMoment(in turns: [Turn], with reader: ScrollViewProxy) async {
        guard let moment = model.moment, let turn = turns.last(where: { $0.start <= moment + 0.5 }) ?? turns.first else { return }
        // Rows get their height only once they are near. The second time it lands exactly.
        reader.scrollTo(turn.id, anchor: .center)
        try? await Task.sleep(for: .milliseconds(80))
        reader.scrollTo(turn.id, anchor: .center)
        shown = turn.id
        try? await Task.sleep(for: .seconds(2.5))
        shown = nil
        if !Task.isCancelled { model.moment = nil }
    }
}
