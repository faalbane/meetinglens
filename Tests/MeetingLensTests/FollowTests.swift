import Testing
@testable import MeetingLens

@MainActor
struct FollowTests {
    private final class Reader: Sendable {}

    @Test func goesOnUntilTheOwnerIsGone() async {
        let settings = AppSettings(defaults: MemoryDefaults(), standardMaker: .highlights)
        var seen: [String] = []
        var reader: Reader? = Reader()
        follow(reader!) { _ in seen.append(settings.language) }
        for language in ["de_DE", "fr_FR"] {
            settings.language = language
            #expect(await eventually { seen.last == language })
        }
        reader = nil
        settings.language = "ja_JP"
        for _ in 0..<10 { await Task.yield() }
        #expect(seen.last == "fr_FR")
    }
}
