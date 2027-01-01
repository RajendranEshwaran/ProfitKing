#if DEBUG
import Foundation

/// Interpreter for Previews: always understands "NVDA drops 5% before earnings".
nonisolated struct PreviewAlertInterpreter: AlertInterpreter {
    var availability: AlertInterpreterAvailability = .available

    func interpret(_ sentence: String) async throws(AlertInterpreterError) -> AlertInterpretation {
        AlertInterpretation(stock: "NVDA", condition: .percentDrop, value: 5, repeatRule: nil, endsAtEarnings: true)
    }
}
#endif
