import AppIntents

/// The same shape as `RollDieIntent`, in an app without a skills bundle.
struct FlipCoinIntent: AppIntent {
    static let title: LocalizedStringResource = "Flip Coin"
    static let description = IntentDescription("Flips a coin and returns heads or tails.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: Bool.random() ? "heads" : "tails")
    }
}
