import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros
import SwiftDiagnostics

public struct InterfaceGenMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        let typeName: String
        let members: MemberBlockItemListSyntax
        let typeModifiers: DeclModifierListSyntax?
        let isActor: Bool
        if let s: StructDeclSyntax = declaration.as(StructDeclSyntax.self) {
            typeName = s.name.text
            members = s.memberBlock.members
            typeModifiers = s.modifiers
            isActor = false
        } else if let c: ClassDeclSyntax = declaration.as(ClassDeclSyntax.self) {
            typeName = c.name.text
            members = c.memberBlock.members
            typeModifiers = c.modifiers
            isActor = false
        } else if let a: ActorDeclSyntax = declaration.as(ActorDeclSyntax.self) {
            typeName = a.name.text
            members = a.memberBlock.members
            typeModifiers = a.modifiers
            isActor = true
        } else if let _: EnumDeclSyntax = declaration.as(EnumDeclSyntax.self) {
            context.diagnose(Diagnostic(node: declaration, message: UnsupportedEnumMessage()))
            return []
        } else {
            return []
        }

        let protocolName = "\(typeName)Protocol"

        let typeAccess = accessLevel(from: typeModifiers)
        var protoMembers: [String] = []

        for member in members {
            // Functions
            if let funcDecl = member.decl.as(FunctionDeclSyntax.self) {
                if memberIsIncluded(givenTypeAccess: typeAccess, memberModifiers: funcDecl.modifiers) {
                    protoMembers.append(funcDecl.asProtocolRequirement())
                }
                continue
            }

            // Variables / Properties
            if let varDecl = member.decl.as(VariableDeclSyntax.self) {
                if memberIsIncluded(givenTypeAccess: typeAccess, memberModifiers: varDecl.modifiers) {
                    protoMembers.append(contentsOf: varDecl.asProtocolRequirements())
                }
                continue
            }
        }

        let body = protoMembers.joined(separator: "\n")
        let inheritance = isActor ? ": Actor" : ""
        let protocolDecl: DeclSyntax = """
        protocol \(raw: protocolName)\(raw: inheritance) {
        \(raw: body)
        }
        """

        let extensionDecl: DeclSyntax = """
        extension \(raw: typeName): \(raw: protocolName) {
        }
        """

        return [protocolDecl, extensionDecl]
    }
}

// MARK: - Helpers

fileprivate enum AccessLevel {
    case open
    case `public`
    case `internal`
    case package
    case `private`
    case `fileprivate`
    case unspecified // no explicit modifier
}

fileprivate func accessLevel(from modifiers: DeclModifierListSyntax?) -> AccessLevel {
    guard let modifiers else { return .unspecified }
    for m in modifiers {
        // Ignore accessor-specific modifiers like `private(set)`
        if let detail = m.detail, isSetToken(detail.detail) {
            continue
        }
        if token(m.name, is: .open) { return .open }
        if token(m.name, is: .public) { return .public }
        if token(m.name, is: .internal) { return .internal }
        if token(m.name, is: .package) { return .package }
        if token(m.name, is: .private) { return .private }
        if token(m.name, is: .fileprivate) { return .fileprivate }
    }
    return .unspecified
}

fileprivate func memberIsIncluded(givenTypeAccess typeAccess: AccessLevel, memberModifiers: DeclModifierListSyntax?) -> Bool {
    let memberAccess = accessLevel(from: memberModifiers)
    switch typeAccess {
    case .open, .public:
        // Only include publicly visible API
        return memberAccess == .public || memberAccess == .open
    case .internal, .package, .unspecified:
        // Include anything not private/fileprivate
        return memberAccess != .private && memberAccess != .fileprivate
    case .private, .fileprivate:
        // Still exclude private/fileprivate members
        return memberAccess != .private && memberAccess != .fileprivate
    }
}

fileprivate func token(_ t: TokenSyntax, is keyword: Keyword) -> Bool {
    if case .keyword(keyword) = t.tokenKind { return true }
    return false
}

fileprivate func isSetToken(_ t: TokenSyntax) -> Bool {
    switch t.tokenKind {
    case .keyword(.set): return true
    case .identifier("set"): return true
    default: return false
    }
}

fileprivate func hasModifier(_ modifiers: DeclModifierListSyntax?, _ keyword: Keyword) -> Bool {
    guard let modifiers else { return false }
    for m in modifiers {
        if token(m.name, is: keyword) { return true }
    }
    return false
}

fileprivate func isNonPrivate(_ modifiers: DeclModifierListSyntax?) -> Bool {
    // Retained for potential future use; now use memberIsIncluded for filtering.
    guard let modifiers else { return true }
    for m in modifiers {
        if token(m.name, is: .private) || token(m.name, is: .fileprivate) { return false }
    }
    return true
}

fileprivate func hasStatic(_ modifiers: DeclModifierListSyntax?) -> Bool {
    guard let modifiers else { return false }
    for m in modifiers {
        if token(m.name, is: .static) || token(m.name, is: .class) { return true }
    }
    return false
}

extension FunctionDeclSyntax {
    func asProtocolRequirement() -> String {
        let name = self.name.text

        // Keep only protocol-allowed modifiers
        var headMods: [String] = []
        if InterfaceGenMacros.hasStatic(self.modifiers) { headMods.append("static") }
        if InterfaceGenMacros.hasModifier(self.modifiers, .mutating) {
            headMods.append("mutating")
        }
        let mods = headMods.isEmpty ? "" : headMods.joined(separator: " ") + " "

        let generics = self.genericParameterClause?.description.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let signature = self.signature.description.trimmingCharacters(in: .whitespacesAndNewlines)
        let whereClause = self.genericWhereClause?.description.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        return "\(mods)func \(name)\(generics)\(signature)\(whereClause.isEmpty ? "" : " " + whereClause)"
    }
}

extension VariableDeclSyntax {
    func asProtocolRequirements() -> [String] {
        var results: [String] = []

        let isStatic = hasStatic(self.modifiers)
        let isLet = self.bindingSpecifier.tokenKind == .keyword(.let)

        for binding in self.bindings {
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
                        if InterfaceGenMacros.token(acc.accessorSpecifier, is: .set) || acc.accessorSpecifier.tokenKind == .identifier("set") {
                            hasSet = true
                            if let m = acc.modifier {
                                if InterfaceGenMacros.token(m.name, is: .private) || InterfaceGenMacros.token(m.name, is: .fileprivate) {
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
            } else {
                // No explicit accessor block. Check for modifiers like `private(set)` on the declaration.
                if InterfaceGenMacros.setterAccessRestrictedByModifier(self.modifiers) {
                    accessorText = "{ get }"
                }
            }

            let head = isStatic ? "static " : ""
            results.append("\(head)var \(name): \(typeDesc) \(accessorText)")
        }

        return results
    }
}

fileprivate func setterAccessRestrictedByModifier(_ modifiers: DeclModifierListSyntax?) -> Bool {
    guard let modifiers else { return false }
    for m in modifiers {
        if (token(m.name, is: .private) || token(m.name, is: .fileprivate)),
           let detail = m.detail,
           isSetToken(detail.detail) {
            return true
        }
    }
    return false
}
