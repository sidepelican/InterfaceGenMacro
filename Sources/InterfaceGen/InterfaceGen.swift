import SwiftSyntaxMacros

@attached(peer, names: suffixed(Protocol))
public macro InterfaceGen() = #externalMacro(module: "InterfaceGenMacros", type: "InterfaceGenMacro")
