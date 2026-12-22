import Foundation

/// Light email checks for forms. The server has the final say.
nonisolated enum EmailAddress {
    /// Whether `candidate` looks like name@domain.tld, with no spaces.
    static func isValid(_ candidate: String) -> Bool {
        candidate.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]+/) != nil
    }

    /// `candidate` without leading or trailing whitespace.
    static func trimmed(_ candidate: String) -> String {
        candidate.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
