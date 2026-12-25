//
//  IntentDetection.swift
//
//
//  Which Swift libraries declare App Intents, read from their syntax.
//

import Foundation
@preconcurrency import PathKit
import SwiftParser
import SwiftSyntax

// MARK: - IntentDetection

/// rules_apple extracts App Intents metadata from a library that carries its
/// hint, and fails the bundle when the hinted graph declares no intent. So a
/// hint follows a declaration, never an import: a library declares intents when
/// a type or extension conforms to a protocol that makes one, or carries a macro
/// that adds such a conformance.
enum IntentDetection { }

// MARK: IntentDetection.Roots

extension IntentDetection {
    /// The names AppIntents itself spells an intent declaration with.
    struct Roots: Equatable, Sendable {
        /// `AppIntent`, `AppEntity`, `AppEnum`, every protocol of the framework
        /// that inherits one of them, and `AppShortcutsProvider`.
        var protocols: Set<String>
        /// The macros whose extension conformances add one of `protocols`.
        var macros: Set<String>

        static let empty = Roots(protocols: [], macros: [])

        /// The protocols every intent declaration ends in.
        static let seeds: Set = ["AppIntent", "AppEntity", "AppEnum"]

        /// A provider declares the shortcuts of the intents it names; Xcode
        /// extracts it like an intent.
        static let shortcutsProvider = "AppShortcutsProvider"

        init(protocols: Set<String>, macros: Set<String>) {
            self.protocols = protocols
            self.macros = macros
        }

        /// The roots one `AppIntents.swiftinterface` declares.
        ///
        /// An interface qualifies every name with its module — `AppIntents::AppIntent`
        /// — a spelling of module selectors this parser does not read, so the
        /// qualifiers are dropped first: a protocol of the framework is named
        /// after itself either way.
        init(interface: String) {
            let unqualified = Self.moduleSelector.stringByReplacingMatches(
                in: interface,
                range: NSRange(interface.startIndex..., in: interface),
                withTemplate: "")
            let collector = InterfaceCollector(viewMode: .sourceAccurate)
            collector.walk(Parser.parse(source: unqualified))

            var protocols = Self.seeds
            var grew = true
            while grew {
                grew = false
                for (name, inherited) in collector.protocols where !protocols.contains(name) {
                    guard !inherited.isDisjoint(with: protocols) else { continue }
                    protocols.insert(name)
                    grew = true
                }
            }
            protocols.insert(Self.shortcutsProvider)

            self.protocols = protocols
            macros = Set(collector.macros.compactMap { macro in
                macro.conformances.isDisjoint(with: protocols) ? nil : macro.name
            })
        }

        /// `Module::`, as an interface spells it before every name.
        private static let moduleSelector = try! NSRegularExpression(pattern: #"\b[A-Za-z_][A-Za-z0-9_]*::"#)

        func union(_ other: Roots) -> Roots {
            Roots(protocols: protocols.union(other.protocols), macros: macros.union(other.macros))
        }
    }
}

// MARK: IntentDetection.Source

extension IntentDetection {
    /// What one source file says about intents: the names it derives from
    /// others, the names its types conform to, and the attributes it applies.
    struct Summary: Sendable {
        /// `protocol P: N`, `typealias T = N` and `extension T: N`: `T` stands
        /// for an intent protocol whenever one of `N` does.
        var derived: [(name: String, from: Set<String>)] = []
        /// The inheritance clauses of struct, class, enum, actor and extension
        /// declarations.
        var conformances: Set<String> = []
        /// Every attribute name, which is how an attached macro is applied.
        var attributes: Set<String> = []

        init(source: String) {
            let collector = SourceCollector(viewMode: .sourceAccurate)
            collector.walk(Parser.parse(source: source))
            derived = collector.derived
            conformances = collector.conformances
            attributes = collector.attributes
        }
    }

    /// The libraries, by identifier, whose sources declare an intent.
    ///
    /// The names an intent can be declared with grow from `roots` across every
    /// library at once: a base protocol in one library makes a conformance in
    /// another an intent. A file is parsed only once it mentions a known name,
    /// and the files that did not are checked again whenever the names grow —
    /// `struct X: MyIntent` never spells `AppIntent`.
    static func libraries(declaringIntentsIn sources: [String: [Path]], roots: Roots) throws -> Set<String> {
        guard !roots.protocols.isEmpty else { return [] }

        struct File {
            let library: String
            let text: String
        }

        var unread: [File] = []
        for (library, paths) in sources {
            for path in paths where path.isFile {
                unread.append(File(library: library, text: try path.read(.utf8)))
            }
        }

        var names = roots.protocols
        var parsed: [(library: String, summary: Summary)] = []
        var progressed = true
        while progressed {
            progressed = false

            let spelled = names.union(roots.macros)
            unread.removeAll { file in
                guard spelled.contains(where: file.text.contains) else { return false }
                parsed.append((file.library, Summary(source: file.text)))
                progressed = true
                return true
            }

            var grew = true
            while grew {
                grew = false
                for (_, summary) in parsed {
                    for derivation in summary.derived where !names.contains(derivation.name) {
                        guard !derivation.from.isDisjoint(with: names) else { continue }
                        names.insert(derivation.name)
                        grew = true
                        progressed = true
                    }
                }
            }
        }

        return Set(parsed.compactMap { library, summary in
            let declares = !summary.conformances.isDisjoint(with: names)
                || !summary.attributes.isDisjoint(with: roots.macros)
            return declares ? library : nil
        })
    }
}

// MARK: - Collectors

/// The names a type refers to, without generic arguments or qualifiers:
/// `A & AppIntents.B<C>` is `A` and `B`.
private func typeNames(_ type: TypeSyntax) -> Set<String> {
    if let identifier = type.as(IdentifierTypeSyntax.self) {
        return [identifier.name.text]
    }
    if let member = type.as(MemberTypeSyntax.self) {
        return [member.name.text]
    }
    if let composition = type.as(CompositionTypeSyntax.self) {
        return composition.elements.reduce(into: []) { names, element in
            names.formUnion(typeNames(element.type))
        }
    }
    if let attributed = type.as(AttributedTypeSyntax.self) {
        return typeNames(attributed.baseType)
    }
    if let constrained = type.as(SomeOrAnyTypeSyntax.self) {
        return typeNames(constrained.constraint)
    }
    return []
}

private func inheritedNames(_ clause: InheritanceClauseSyntax?) -> Set<String> {
    clause?.inheritedTypes.reduce(into: []) { names, inherited in
        names.formUnion(typeNames(inherited.type))
    } ?? []
}

// MARK: - InterfaceCollector

private final class InterfaceCollector: SyntaxVisitor {
    var protocols: [(String, Set<String>)] = []
    var macros: [(name: String, conformances: Set<String>)] = []

    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        protocols.append((node.name.text, inheritedNames(node.inheritanceClause)))
        return .skipChildren
    }

    override func visit(_ node: MacroDeclSyntax) -> SyntaxVisitorContinueKind {
        var conformances: Set<String> = []
        for case .attribute(let attribute) in node.attributes {
            guard
                attribute.attributeName.trimmedDescription == "attached",
                case .argumentList(let arguments) = attribute.arguments
            else { continue }

            /// `conformances:` labels the first of a run of unlabelled names,
            /// which ends at the next label.
            var listing = false
            for argument in arguments {
                if let label = argument.label?.text {
                    listing = label == "conformances"
                }
                guard listing else { continue }
                if let reference = argument.expression.as(DeclReferenceExprSyntax.self) {
                    conformances.insert(reference.baseName.text)
                } else if let member = argument.expression.as(MemberAccessExprSyntax.self) {
                    conformances.insert(member.declName.baseName.text)
                }
            }
        }
        macros.append((node.name.text, conformances))
        return .skipChildren
    }
}

// MARK: - SourceCollector

private final class SourceCollector: SyntaxVisitor {
    var derived: [(name: String, from: Set<String>)] = []
    var conformances: Set<String> = []
    var attributes: Set<String> = []

    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        derived.append((node.name.text, inheritedNames(node.inheritanceClause)))
        return .visitChildren
    }

    override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
        derived.append((node.name.text, typeNames(node.initializer.value)))
        return .visitChildren
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        let inherited = inheritedNames(node.inheritanceClause)
        for name in typeNames(node.extendedType) {
            derived.append((name, inherited))
        }
        conformances.formUnion(inherited)
        return .visitChildren
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        conformances.formUnion(inheritedNames(node.inheritanceClause))
        return .visitChildren
    }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        conformances.formUnion(inheritedNames(node.inheritanceClause))
        return .visitChildren
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        conformances.formUnion(inheritedNames(node.inheritanceClause))
        return .visitChildren
    }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        conformances.formUnion(inheritedNames(node.inheritanceClause))
        return .visitChildren
    }

    override func visit(_ node: AttributeSyntax) -> SyntaxVisitorContinueKind {
        attributes.formUnion(typeNames(node.attributeName))
        return .visitChildren
    }
}
