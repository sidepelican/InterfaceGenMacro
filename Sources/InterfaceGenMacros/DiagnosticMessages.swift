import SwiftDiagnostics

struct UnsupportedEnumMessage: DiagnosticMessage {
    var message: String { "InterfaceGen does not support enums; no protocol generated" }
    var diagnosticID: MessageID { .init(domain: "InterfaceGen", id: "unsupported-enum") }
    var severity: DiagnosticSeverity { .warning }
}
