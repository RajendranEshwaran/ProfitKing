import Foundation
import FoundationModels
import os

/// Reads alert sentences with Apple's on-device language model. Nothing leaves the device.
///
/// The model finds the stock and the direction, which take understanding. `AlertPhraseReader`
/// reads the amount and the rest, which must be exact.
nonisolated struct OnDeviceAlertInterpreter: AlertInterpreter {
    private static let logger = Logger(subsystem: "com.profitking", category: "OnDeviceAlertInterpreter")
    private static let instructions = """
        The user writes a request for a stock price alert. Find which stock it is about, \
        and which way the price has to move.
        Answer with the stock's US ticker symbol, as AAPL for Apple. Leave it empty if no stock or company is named.
        """

    /// The model's answer.
    @Generable
    nonisolated struct Reading {
        @Guide(description: "The US ticker symbol of the stock in the request, or empty")
        var stock: String
        @Guide(description: "up for rises, gains, climbs. down for drops, falls, loses. either for moves, changes, swings")
        var direction: Direction
    }

    @Generable
    nonisolated enum Direction { case up, down, either }

    var availability: AlertInterpreterAvailability {
        switch SystemLanguageModel.default.availability {
        case .available: .available
        case .unavailable(.appleIntelligenceNotEnabled): .turnedOff
        case .unavailable(.modelNotReady): .notReady
        case .unavailable: .unsupportedDevice
        }
    }

    func interpret(_ sentence: String) async throws(AlertInterpreterError) -> AlertInterpretation {
        let phrases = AlertPhraseReader(sentence)
        // Check what code can check first, so a hopeless sentence doesn't wait for the model.
        try Self.checkSupported(phrases)
        let reading: Reading
        do {
            // A new session each time, so one sentence never affects the next.
            let session = LanguageModelSession(instructions: Self.instructions)
            let options = GenerationOptions(sampling: .greedy)
            reading = try await session.respond(to: "Request: \(sentence)", generating: Reading.self, options: options).content
        } catch LanguageModelSession.GenerationError.guardrailViolation,
                LanguageModelSession.GenerationError.refusal,
                LanguageModelSession.GenerationError.unsupportedLanguageOrLocale {
            throw .notUnderstood
        } catch {
            Self.logger.error("The on-device model failed: \(String(describing: error), privacy: .public)")
            throw .failed
        }
        return try Self.interpretation(of: reading, phrases: phrases)
    }

    /// Throws for a sentence with no amount, or one that asks for something alerts can't do.
    static func checkSupported(_ phrases: AlertPhraseReader) throws(AlertInterpreterError) {
        switch phrases.amount {
        case nil: throw .notUnderstood
        case .dollarMove: throw .unsupported(.dollarMove)
        case .percent where phrases.hasOtherReference: throw .unsupported(.reference)
        case .percent, .price: break
        }
        if phrases.hasOtherEnd { throw .unsupported(.endDate) }
    }

    /// Combines the model's answer with the parts read by code.
    static func interpretation(
        of reading: Reading, phrases: AlertPhraseReader
    ) throws(AlertInterpreterError) -> AlertInterpretation {
        try checkSupported(phrases)
        let stock = reading.stock.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard !stock.isEmpty else { throw .notUnderstood }
        let direction = phrases.isEitherWay ? .either : reading.direction

        let condition: AlertCondition
        let value: Double
        switch (phrases.amount, direction) {
        case (.percent(let percent), .up): (condition, value) = (.percentRise, percent)
        case (.percent(let percent), .down): (condition, value) = (.percentDrop, percent)
        case (.percent(let percent), .either): (condition, value) = (.percentMove, percent)
        case (.price(let price, isAbove: true), _), (.price(let price, isAbove: nil), .up): (condition, value) = (.above, price)
        case (.price(let price, isAbove: false), _), (.price(let price, isAbove: nil), .down): (condition, value) = (.below, price)
        case (.price, .either): throw .unsupported(.direction)
        case (.dollarMove, _), (nil, _): throw .notUnderstood
        }
        return AlertInterpretation(stock: stock, condition: condition, value: value,
                                   repeatRule: phrases.repeatRule, endsAtEarnings: phrases.endsAtEarnings)
    }
}
