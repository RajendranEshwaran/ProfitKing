import Foundation

/// Reads the exact parts of an English alert sentence: the amount, how often, and when it ends.
/// Pure logic. Language models get numbers and units wrong too often to be trusted with them.
nonisolated struct AlertPhraseReader: Sendable {
    /// What the number in the sentence means.
    enum Amount: Equatable, Sendable {
        case percent(Double)
        /// A price to reach. The direction is nil when the words don't say, as in "gets to $150".
        case price(Double, isAbove: Bool?)
        /// A change in dollars, as "drops $5".
        case dollarMove(Double)
    }

    private static let aboveWords: Set<String> = ["above", "over", "past", "exceeds", "tops"]
    private static let belowWords: Set<String> = ["below", "under", "beneath"]
    private static let targetWords: Set<String> = ["to", "at", "hits", "hit", "reaches", "reach", "crosses", "cross", "than", "touches"]
    private static let referenceWords: Set<String> = ["high", "highs", "low", "lows", "peak", "bought", "paid", "purchase", "average", "open"]
    private static let moveWords: Set<String> = ["move", "moves", "swing", "swings", "change", "changes", "either"]
    private static let directionWords: Set<String> = ["up", "down", "higher", "lower"]
    private static let endWords: Set<String> = ["before", "until", "till", "by"]
    private static let spelledNumbers = [
        "one": 1.0, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
        "eight": 8, "nine": 9, "ten": 10, "fifteen": 15, "twenty": 20,
    ]

    private let text: String
    private let words: [String]

    init(_ sentence: String) {
        text = sentence.lowercased()
        words = text.split { !$0.isLetter }.map(String.init)
    }

    /// The first amount in the sentence, or nil if there is none.
    var amount: Amount? {
        if let match = text.firstMatch(of: /([0-9][0-9,]*(?:\.[0-9]+)?|\.[0-9]+)\s*(%|percent|pct)/),
           let value = Self.number(match.output.1) {
            return .percent(value)
        }
        if let match = text.firstMatch(of: /([a-z]+)\s+percent/), let value = Self.spelledNumbers[String(match.output.1)] {
            return .percent(value)
        }
        guard let match = text.firstMatch(of: /(?:^|[\s$])([0-9][0-9,]*(?:\.[0-9]+)?)/),
              let value = Self.number(match.output.1) else { return nil }
        let before = text[..<match.range.lowerBound].split { !$0.isLetter }.last.map(String.init) ?? ""
        if Self.aboveWords.contains(before) { return .price(value, isAbove: true) }
        if Self.belowWords.contains(before) { return .price(value, isAbove: false) }
        // "drops to $150", "higher than $150"
        if Self.targetWords.contains(before) { return .price(value, isAbove: nil) }
        return .dollarMove(value)
    }

    /// How often to alert, or nil if the sentence doesn't say.
    var repeatRule: AlertRepeat? {
        if text.contains(/\b(?:once|one time) (?:a|per|each|every) day\b|\bdaily\b/) { return .oncePerDay }
        if text.contains(/\b(?:every|each) ?time\b|\bwhenever\b|\balways\b/) { return .everyCrossing }
        if text.contains(/\bonce\b|\bone time\b/) { return .once }
        return nil
    }

    /// The sentence is about a move in any direction, as "moves 3%" but not "moves up 3%".
    var isEitherWay: Bool {
        words.contains { Self.moveWords.contains($0) } && !words.contains { Self.directionWords.contains($0) }
    }

    var endsAtEarnings: Bool { hasEnd && words.contains { $0.hasPrefix("earning") } }

    /// The sentence sets an end that isn't earnings, as "before Friday".
    var hasOtherEnd: Bool { hasEnd && !endsAtEarnings }

    /// A move is measured from something other than the previous close, as "from its high".
    var hasOtherReference: Bool {
        words.contains("from") && words.contains { Self.referenceWords.contains($0) }
    }

    private var hasEnd: Bool { words.contains { Self.endWords.contains($0) } }

    private static func number(_ text: Substring) -> Double? {
        Double(text.replacing(",", with: "")).flatMap { $0 > 0 ? $0 : nil }
    }
}
