import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main struct InterfaceGenPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        InterfaceGenMacro.self,
    ]
}
