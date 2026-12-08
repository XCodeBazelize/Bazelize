import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - StringifyMacro

/// `#stringify(1 + 1)` becomes `(1 + 1, "1 + 1")`. Public so that the
/// expansion test can name it.
public struct StringifyMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in _: some MacroExpansionContext) throws
        -> ExprSyntax
    {
        guard let argument = node.arguments.first?.expression else {
            fatalError("#stringify takes one argument")
        }

        return "(\(argument), \(literal: argument.description))"
    }
}

// MARK: - StringifyPlugin

@main
struct StringifyPlugin: CompilerPlugin {
    let providingMacros: [any Macro.Type] = [StringifyMacro.self]
}
