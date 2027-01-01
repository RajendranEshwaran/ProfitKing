import Foundation

/// Why a sentence couldn't be turned into an alert.
nonisolated enum AlertInterpreterError: Error, Equatable, Sendable {
    /// The sentence doesn't describe a price alert with a stock and an amount.
    case notUnderstood
    /// It asks for something alerts can't do, such as a move in dollars or a custom end date.
    case unsupported(Unsupported)
    /// The model couldn't run.
    case failed

    enum Unsupported: Equatable, Sendable {
        /// A change in dollars, as "drops $5".
        case dollarMove
        /// A move measured from something other than the previous close.
        case reference
        /// An end other than the next earnings report.
        case endDate
        /// A price with no direction, as "hits $150".
        case direction
    }
}

/// Whether sentences can be interpreted on this device.
nonisolated enum AlertInterpreterAvailability: Equatable, Sendable {
    case available
    /// The device can't run the model at all.
    case unsupportedDevice
    /// Apple Intelligence is switched off in iOS Settings.
    case turnedOff
    /// The model is still downloading.
    case notReady
}

/// Turns a sentence into the alert it describes.
nonisolated protocol AlertInterpreter: Sendable {
    var availability: AlertInterpreterAvailability { get }
    func interpret(_ sentence: String) async throws(AlertInterpreterError) -> AlertInterpretation
}
