import AppKit
import SwiftUI

/// The teal and violet of the icon, dark enough to read on white and light enough to read on black.
extension Color {
    /// What you said, and everything that can be pressed.
    static let you = adaptive(light: 0x08756F, dark: 0x5EDBD1)
    /// What the others said.
    static let others = adaptive(light: 0x6943C6, dark: 0xBBA7FF)
    static let live = adaptive(light: 0xCB2F2B, dark: 0xFF736B)
    /// Behind the white words on the Stop button.
    static let stop = Color(red: 0.8, green: 0.18, blue: 0.17)
    static let caution = adaptive(light: 0x8A4F00, dark: 0xFFC163)
    /// Behind text that is written and read.
    static let paper = adaptive(light: 0xFFFFFF, dark: 0x1A1D1F)
    /// Behind things that lie on the paper.
    static let card = adaptive(light: 0xF3F7F7, dark: 0x24292B)

    static func of(_ speaker: Speaker) -> Color { speaker == .you ? .you : .others }

    private static func adaptive(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

/// A round check box, like in Reminders.
struct CheckCircle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15))
                    .foregroundStyle(configuration.isOn ? AnyShapeStyle(Color.you) : AnyShapeStyle(Color.softText))
                configuration.label
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// A moment in the meeting. Pressing it shows the place in the transcript.
struct MomentButton: View {
    let time: TimeInterval
    let show: (TimeInterval) -> Void

    var body: some View {
        Button { show(time) } label: {
            Text(time.timecode)
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.softText)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.card, in: .capsule)
        }
        .buttonStyle(.plain)
        .help("Show this in the transcript")
        .accessibilityLabel("Show \(time.timecode) in the transcript")
    }
}

/// Something the person should know, with what they can do about it.
struct Notice<Actions: View>: View {
    var symbol = "exclamationmark.triangle.fill"
    var color = Color.caution
    let text: String
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                HStack(spacing: 8) { actions() }.controlSize(.small)
            }
            Spacer(minLength: 0)
        }
        .font(.callout)
        .padding(12)
        .background(color.opacity(0.10), in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(color.opacity(0.25)) }
        .accessibilityElement(children: .contain)
    }
}

extension Notice where Actions == EmptyView {
    init(symbol: String = "exclamationmark.triangle.fill", color: Color = .caution, text: String) {
        self.init(symbol: symbol, color: color, text: text) { EmptyView() }
    }
}
