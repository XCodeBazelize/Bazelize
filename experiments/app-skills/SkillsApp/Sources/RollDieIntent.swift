import AppIntents

/// The tool intent the `demo-skill` skill tells Siri to call.
struct RollDieIntent: AppIntent {
    static let title: LocalizedStringResource = "Roll Die"
    static let description = IntentDescription("Rolls a six-sided die and returns the result.")

    func perform() async throws -> some IntentResult & ReturnsValue<Int> {
        .result(value: Int.random(in: 1...6))
    }
}
