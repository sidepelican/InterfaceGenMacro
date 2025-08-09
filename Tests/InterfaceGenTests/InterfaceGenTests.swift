import XCTest
import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport

@testable import InterfaceGenMacros

// Macro registration used by tests
private let macros: [String: Macro.Type] = [
    "InterfaceGen": InterfaceGenMacro.self
]

final class InterfaceGenTests: XCTestCase {
    func testGeneratesProtocolAndConformance() {
        assertMacroExpansion(
            """
            @InterfaceGen
            struct MyStruct {
                func foo() -> Int { 43 }
                var bar: String
                private var baz: Int
            }
            """,
            expandedSource: """
            struct MyStruct {
                func foo() -> Int { 43 }
                var bar: String
                private var baz: Int
            }

            protocol MyStructProtocol {
                func foo() -> Int
                var bar: String {
                    get
                    set
                }
            }

            extension MyStruct: MyStructProtocol {
            }
            """,
            macros: macros
        )
    }
}
