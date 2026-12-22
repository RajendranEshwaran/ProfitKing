import Foundation

/// How strong a new password is. Drives the meter on Sign up.
nonisolated enum PasswordStrength: Int, Comparable, Sendable {
    case empty = 0
    case weak
    case fair
    case good
    case strong

    /// The minimum length accepted for a new account.
    static let minimumLength = 8

    /// Scores `password` on length and character variety.
    static func evaluate(_ password: String) -> PasswordStrength {
        guard !password.isEmpty else { return .empty }
        guard password.count >= minimumLength else { return .weak }
        let kinds = [
            password.contains(where: \.isLowercase),
            password.contains(where: \.isUppercase),
            password.contains(where: \.isNumber),
            password.contains { !$0.isLetter && !$0.isNumber },
        ].filter { $0 }.count
        let lengthBonus = password.count >= 12 ? 1 : 0
        switch kinds + lengthBonus {
        case ...1: return .weak
        case 2: return .fair
        case 3: return .good
        default: return .strong
        }
    }

    /// Whether a new account may use a password this strong.
    var isAcceptable: Bool { self >= .fair }

    /// Filled segments out of four.
    var filledSegments: Int { rawValue }

    /// Short advice shown under the meter.
    var message: String {
        switch self {
        case .empty: String(localized: "At least \(Self.minimumLength) characters")
        case .weak: String(localized: "Weak · use \(Self.minimumLength)+ characters with numbers or symbols")
        case .fair: String(localized: "Fair · add a capital letter or symbol")
        case .good: String(localized: "Good · add a symbol to max it out")
        case .strong: String(localized: "Strong")
        }
    }

    static func < (lhs: PasswordStrength, rhs: PasswordStrength) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
