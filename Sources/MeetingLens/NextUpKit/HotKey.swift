import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

/// A key combination that works in every app, such as Control-Option-N.
struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    /// Carbon's modifier flags.
    var modifiers: UInt32

    init(keyCode: Int, _ modifiers: NSEvent.ModifierFlags) {
        self.keyCode = UInt32(keyCode)
        self.modifiers = [(NSEvent.ModifierFlags.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
            .reduce(0) { modifiers.contains($1.0) ? $0 | UInt32($1.1) : $0 }
    }

    /// Nil for keys that every app needs itself, such as letters and Command-V. A shortcut needs Control or
    /// Option, or Command together with Shift.
    init?(_ event: NSEvent) {
        self.init(keyCode: Int(event.keyCode), event.modifierFlags)
        let held = event.modifierFlags
        guard !held.isDisjoint(with: [.control, .option]) || held.isSuperset(of: [.command, .shift]) else { return nil }
    }

    var title: String {
        [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .reduce("") { modifiers & UInt32($1.0) != 0 ? $0 + $1.1 : $0 } + keyName
    }

    private var keyName: String {
        let named = [
            kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Escape: "⎋",
            kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_Home: "↖", kVK_End: "↘",
            kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
            kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        ]
        return named[Int(keyCode)] ?? printed ?? "Key \(keyCode)"
    }

    /// What this key types on the current keyboard layout.
    private var printed: String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let layout = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        var dead: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = layout.withUnsafeBytes {
            UCKeyTranslate($0.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
                           UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, characters.count, &length, &characters)
        }
        let text = String(utf16CodeUnits: characters, count: length).trimmingCharacters(in: .whitespacesAndNewlines)
        return status == noErr && !text.isEmpty ? text.uppercased() : nil
    }
}

/// Runs an action when the shortcut is pressed in any app. Needs no permission. Let go of it to
/// give the keys back.
@MainActor
final class HotKey {
    /// Set while somebody chooses a new shortcut. Until then no shortcut runs anything.
    fileprivate(set) static weak var recorder: ShortcutRecorder?

    private static var actions: [UInt32: @MainActor () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var handler: EventHandlerRef?
    private let id: UInt32
    private nonisolated(unsafe) var reference: EventHotKeyRef?

    /// Nil when macOS refuses. It does not when another app uses the same keys: then both apps get them.
    init?(_ shortcut: Shortcut, action: @escaping @MainActor () -> Void) {
        id = Self.nextID
        Self.nextID += 1
        Self.installHandler()
        let name = EventHotKeyID(signature: 0x4E585550, id: id)
        guard RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, name, GetApplicationEventTarget(), 0, &reference) == noErr else { return nil }
        Self.actions[id] = action
    }

    deinit {
        if let reference { UnregisterEventHotKey(reference) }
        let id = id
        Task { @MainActor in Self.actions[id] = nil }
    }

    private static func installHandler() {
        guard handler == nil else { return }
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var name = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &name)
            let id = name.id
            MainActor.assumeIsolated {
                // Pressing the shortcut that is already set means keeping it.
                if let recorder = HotKey.recorder { recorder.stop() } else { HotKey.actions[id]?() }
            }
            return noErr
        }, 1, &pressed, nil, &handler)
    }
}

/// Waits for the keys of a new shortcut, but only as long as the same window has the keyboard. Otherwise the
/// next keys typed somewhere else would become the shortcut.
@MainActor
final class ShortcutRecorder: ObservableObject {
    @Published private(set) var isRecording = false
    private var monitor: Any?
    private var leaving: AnyCancellable?

    /// - Parameter done: gets the new shortcut, or nil for none. Not called when the old one stays.
    func start(done: @escaping (Shortcut?) -> Void) {
        stop()
        isRecording = true
        HotKey.recorder = self
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self.map { $0.take(event, done: done) } ?? event
        }
        leaving = NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.stop() } }
    }

    func stop() {
        guard isRecording else { return }
        isRecording = false
        HotKey.recorder = nil
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        leaving = nil
    }

    /// Gives back what is not meant for it: Command-W still closes the window.
    func take(_ event: NSEvent, done: (Shortcut?) -> Void) -> NSEvent? {
        let isPlain = event.modifierFlags.isDisjoint(with: [.control, .option, .command])
        switch Int(event.keyCode) {
        case kVK_Escape where isPlain:
            stop()
        case kVK_Delete where isPlain, kVK_ForwardDelete where isPlain:
            stop()
            done(nil)
        default:
            if let new = Shortcut(event) {
                stop()
                done(new)
            } else if isPlain {
                NSSound.beep()
            } else {
                stop()
                return event
            }
        }
        return nil
    }
}

/// A button that shows a shortcut and records a new one. Escape keeps the old one, Delete removes it.
struct ShortcutField: View {
    @Binding var shortcut: Shortcut?
    /// True when macOS refused the shortcut that is shown.
    var isTaken = false
    @StateObject private var recorder = ShortcutRecorder()

    private static let hint = "Escape to cancel, Delete for none"

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Button(recorder.isRecording ? "Press the new shortcut" : shortcut?.title ?? "None") {
                if recorder.isRecording { recorder.stop() } else { recorder.start { shortcut = $0 } }
            }
            .accessibilityLabel("Shortcut")
            .accessibilityValue(recorder.isRecording ? "Press the new shortcut. \(Self.hint)" : shortcut?.title ?? "None")
            if recorder.isRecording {
                Text(Self.hint).font(.caption).foregroundStyle(Color.softText)
            } else if isTaken {
                ProblemText("macOS did not accept this shortcut. Choose another one.")
            }
        }
        .onDisappear(perform: recorder.stop)
    }
}
