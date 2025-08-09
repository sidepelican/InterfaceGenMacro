import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct InterfaceGenMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // Determine the type name and its members by checking
        // the concrete declaration kind individually. This avoids
        // complex optional-coalescing chains that stress the type-checker.
        let typeName: String
        let members: MemberBlockItemListSyntax
        if let s: StructDeclSyntax = declaration.as(StructDeclSyntax.self) {
            typeName = s.name.text
            members = s.memberBlock.members
        } else if let c: ClassDeclSyntax = declaration.as(ClassDeclSyntax.self) {
            typeName = c.name.text
            members = c.memberBlock.members
        } else if let a: ActorDeclSyntax = declaration.as(ActorDeclSyntax.self) {
            typeName = a.name.text
            members = a.memberBlock.members
        } else if let e: EnumDeclSyntax = declaration.as(EnumDeclSyntax.self) {
            typeName = e.name.text
            members = e.memberBlock.members
        } else {
            // Only attach to type declarations
            return []
        }

        let protocolName = "\(typeName)Protocol"

        var protoMembers: [String] = []

        for member in members {
            // Functions
            if let funcDecl = member.decl.as(FunctionDeclSyntax.self) {
                if isNonPrivate(funcDecl.modifiers) {
                    if let sig = functionProtocolRequirement(funcDecl) {
                        protoMembers.append(sig)
                    }
                }
                continue
            }

            // Variables / Properties
            if let varDecl = member.decl.as(VariableDeclSyntax.self) {
                if isNonPrivate(varDecl.modifiers) {
                    protoMembers.append(contentsOf: variableProtocolRequirements(varDecl))
                }
                continue
            }
        }

        let body = protoMembers.joined(separator: "\n")
        let protoDecl: DeclSyntax = """
        protocol \(raw: protocolName) {
        \(raw: body)
        }
        """

        let ext: DeclSyntax = """
        extension \(raw: typeName): \(raw: protocolName) {
        }
        """

        return [protoDecl, ext]
    }
}

// MARK: - Helpers

fileprivate func isNonPrivate(_ modifiers: DeclModifierListSyntax?) -> Bool {
    guard let modifiers else { return true }
    for m in modifiers {
        let name = m.name.text
        if name == "private" || name == "fileprivate" { return false }
    }
    return true
}

fileprivate func hasStatic(_ modifiers: DeclModifierListSyntax?) -> Bool {
    guard let modifiers else { return false }
    for m in modifiers {
        let name = m.name.text
        if name == "static" || name == "class" { return true }
    }
    return false
}

fileprivate func functionProtocolRequirement(_ fn: FunctionDeclSyntax) -> String? {
    // Skip initializers/deinitializers (not FunctionDeclSyntax anyway)
    let name = fn.name.text
    guard !name.isEmpty else { return nil }

    // Keep only protocol-allowed modifiers
    var headMods: [String] = []
    if hasStatic(fn.modifiers) { headMods.append("static") }
    if fn.modifiers.contains(where: { $0.name.text == "mutating" }) {
        headMods.append("mutating")
    }
    let mods = headMods.isEmpty ? "" : headMods.joined(separator: " ") + " "

    let generics = fn.genericParameterClause?.description.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let signature = fn.signature.description.trimmingCharacters(in: .whitespacesAndNewlines)
    let whereClause = fn.genericWhereClause?.description.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

    return "\(mods)func \(name)\(generics)\(signature)\(whereClause.isEmpty ? "" : " " + whereClause)"
}

fileprivate func variableProtocolRequirements(_ varDecl: VariableDeclSyntax) -> [String] {
    var results: [String] = []

    let isStatic = hasStatic(varDecl.modifiers)
    let isLet = varDecl.bindingSpecifier.tokenKind == .keyword(.let)

    for binding in varDecl.bindings {
        // Only simple identifier patterns are supported
        guard let ident = binding.pattern.as(IdentifierPatternSyntax.self) else { continue }
        guard let typeAnn = binding.typeAnnotation else { continue }

        let name = ident.identifier.text
        let typeDesc = typeAnn.type.description.trimmingCharacters(in: .whitespacesAndNewlines)

        var accessorText = "{ get set }"

        if isLet {
            accessorText = "{ get }"
        } else if let accessorBlock = binding.accessorBlock {
            switch accessorBlock.accessors {
            case .getter:
                accessorText = "{ get }"
            case .accessors(let list):
                var hasSet = false
                var setIsPrivate = false
                for acc in list {
                    let kind = acc.accessorSpecifier.text
                    if kind == "set" {
                        hasSet = true
                        if let m = acc.modifier {
                            let name = m.name.text
                            if name == "private" || name == "fileprivate" {
                                setIsPrivate = true
                            }
                        }
                    }
                }
                if hasSet && !setIsPrivate {
                    accessorText = "{ get set }"
                } else {
                    accessorText = "{ get }"
                }
            }
        }

        let head = isStatic ? "static " : ""
        results.append("\(head)var \(name): \(typeDesc) \(accessorText)")
    }

    return results
}

// previously supported an optional `conform:` argument; now always conforms

@main
struct InterfaceGenPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        InterfaceGenMacro.self,
    ]
}
