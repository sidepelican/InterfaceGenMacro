import SwiftSyntaxMacros

// Generates a peer type named by suffixing "Protocol" to the original type.
@attached(peer, names: suffixed(Protocol))
public macro InterfaceGen() = #externalMacro(module: "InterfaceGenMacros", type: "InterfaceGenMacro")
