import NaturalLanguage

/// Finds what a sentence is about: its nouns and names. In languages without a grammar on this Mac
/// that is every longer word.
struct Topics {
    private let tagger = NLTagger(tagSchemes: [.lexicalClass])

    func topics(in text: String) -> Set<String> {
        tagger.string = text
        var topics: Set<String> = []
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .lexicalClass, options: [.omitPunctuation, .omitWhitespace]) { tag, range in
            let word = text[range].lowercased()
            if tag == .noun && word.count > 2 || (tag == nil || tag == .otherWord) && word.count > 1 { topics.insert(word) }
            return true
        }
        return topics
    }
}
