import CoreGraphics
import Foundation

// Presses "Allow" in the questions that macOS asks about permissions, like a person would. Only for GitHub's Macs.
// Prints every window it sees once, so that the log shows who asked and where.
setvbuf(stdout, nil, _IOLBF, 0)
var seen: Set<String> = []
let ours: Set<String> = ["Window Server", "Dock", "Finder", "MeetingLens", "Control Center", "Spotlight", "WindowManager", "Wallpaper"]

func click(_ point: CGPoint) {
    for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
        usleep(120_000)
    }
}

while true {
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    for window in windows {
        guard let owner = window[kCGWindowOwnerName as String] as? String, let box = window[kCGWindowBounds as String] as? NSDictionary,
              let place = CGRect(dictionaryRepresentation: box) else { continue }
        let line = "\(owner) \(Int(place.minX)),\(Int(place.minY)) \(Int(place.width))x\(Int(place.height))"
        if seen.insert(line).inserted { print(line) }
        // The question is about 260 points wide, with Allow at the bottom right.
        guard !ours.contains(owner), (220...420).contains(place.width), (160...520).contains(place.height) else { continue }
        click(CGPoint(x: place.minX + place.width * 0.72, y: place.maxY - 30))
        print("pressed in \(owner)")
    }
    usleep(900_000)
}
