import SwiftUI

/// Questions about one meeting, and the answers above them.
struct AskBar: View {
    @Bindable var model: AppModel
    let meeting: Meeting
    @State private var question = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 8) {
            if model.showsAnswers, hasAnswers { answers } else if isFocused, question.isEmpty { suggestions }
            HStack(spacing: 10) {
                Image(systemName: "bubble.left.and.text.bubble.right").foregroundStyle(Color.you).accessibilityHidden(true)
                TextField("Ask about this meeting", text: $question, prompt: Text("Ask about this meeting").foregroundStyle(Color.softText))
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($isFocused)
                    .onSubmit(ask)
                if !model.showsAnswers, !meeting.answers.isEmpty {
                    Button(meeting.answers.count == 1 ? "1 answer" : "\(meeting.answers.count) answers") { model.showsAnswers = true }
                        .buttonStyle(.plain).font(.callout).foregroundStyle(Color.you)
                }
                Button("Ask", systemImage: "arrow.up.circle.fill", action: ask)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .font(.system(size: 22))
                    .foregroundStyle(question.isBlank || isBusy ? Color.softText.opacity(0.5) : .you)
                    .disabled(question.isBlank || isBusy)
                    .help("Ask")
            }
            .padding(.leading, 16)
            .padding(.trailing, 10)
            .frame(height: 44)
            .glassEffect(.regular, in: .capsule)
            Text(MakerNote.text(for: .questions, model: model)).font(.caption).foregroundStyle(Color.softText).lineLimit(1)
        }
        .frame(maxWidth: 640)
        .padding(.horizontal, 36)
        .frame(maxWidth: .infinity)
        .onChange(of: model.desk.problems[meeting.id]) { _, problem in
            if let failed = problem?.question, question.isEmpty { question = failed }
        }
    }

    private var isBusy: Bool { model.desk.work[meeting.id] != nil }

    private var hasAnswers: Bool {
        !meeting.answers.isEmpty || model.desk.problems[meeting.id]?.question != nil || current != nil
    }

    private var current: (question: String, text: String)? {
        if case .answer(let question, let text) = model.desk.work[meeting.id] { (question, text) } else { nil }
    }

    private var suggestions: some View {
        HStack(spacing: 8) {
            ForEach(Question.suggestions, id: \.self) { text in
                Button(text) {
                    question = text
                    ask()
                }
                .buttonStyle(.glass)
            }
        }
    }

    private func ask() {
        guard !question.isBlank, !isBusy else { return }
        model.desk.ask(question, about: meeting.id)
        guard isBusy else { return }
        question = ""
        model.showsAnswers = true
    }

    private var answers: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Answers").font(.headline)
                Spacer()
                Button("Hide answers", systemImage: "chevron.down") { model.showsAnswers = false }
                    .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(Color.softText).help("Hide answers")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(meeting.answers) { AnswerView(question: $0.question, text: $0.text, times: $0.times, show: model.show) }
                    if let current {
                        AnswerView(question: current.question, text: current.text, isWriting: true, show: model.show)
                        Button("Cancel") { model.desk.cancel(meeting.id) }.controlSize(.small)
                    }
                    if let problem = model.desk.problems[meeting.id], problem.question != nil {
                        ProblemNotice(model: model, meeting: meeting, problem: problem)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .defaultScrollAnchor(.bottom)
            .frame(maxHeight: 280)
            .fixedSize(horizontal: false, vertical: true)
        }
        .background(Color.paper, in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.separator) }
        .shadow(color: .black.opacity(0.14), radius: 18, y: 6)
    }
}

private struct AnswerView: View {
    let question: String
    let text: String
    var times: [TimeInterval] = []
    var isWriting = false
    let show: (TimeInterval) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(question).font(.system(size: 14, weight: .semibold))
            if text.isEmpty, isWriting {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Reading the transcript").foregroundStyle(Color.softText)
                }
            } else {
                Text(SafeLinks.text(text)).font(.system(size: 14)).lineSpacing(3).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !times.isEmpty {
                HStack(spacing: 6) {
                    Text("Based on").font(.caption).foregroundStyle(Color.softText)
                    ForEach(times, id: \.self) { MomentButton(time: $0, show: show) }
                }
            }
        }
    }
}
