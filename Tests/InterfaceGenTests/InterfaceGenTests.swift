import XCTest
import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport

@testable import InterfaceGenMacros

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

    func testAccessLevelsAndSetters() {
        assertMacroExpansion(
            """
            @InterfaceGen
            struct S {
                func foo() -> Int { 1 }
                public func pub() {}
                var a: Int
                public var b: String
                private var c: Int
                private(set) var d: Int
                let e: String
            }
            """,
            expandedSource: """
            struct S {
                func foo() -> Int { 1 }
                public func pub() {}
                var a: Int
                public var b: String
                private var c: Int
                private(set) var d: Int
                let e: String
            }

            protocol SProtocol {
                func foo() -> Int
                func pub()
                var a: Int {
                    get
                    set
                }
                var b: String {
                    get
                    set
                }
                var d: Int {
                    get
                }
                var e: String {
                    get
                }
            }

            extension S: SProtocol {
            }
            """,
            macros: macros
        )
    }

    func testStaticAndMutating() {
        assertMacroExpansion(
            """
            @InterfaceGen
            struct T {
                static func sf() {}
                static var sv: Int
                mutating func inc() {}
            }
            """,
            expandedSource: """
            struct T {
                static func sf() {}
                static var sv: Int
                mutating func inc() {}
            }

            protocol TProtocol {
                static func sf()
                static var sv: Int {
                    get
                    set
                }
                mutating func inc()
            }

            extension T: TProtocol {
            }
            """,
            macros: macros
        )
    }

    func testClassMethodsAndInitializersExcluded() {
        assertMacroExpansion(
            """
            @InterfaceGen
            class C {
                class func cf() {}
                init() {}
                var x: Int
            }
            """,
            expandedSource: """
            class C {
                class func cf() {}
                init() {}
                var x: Int
            }

            protocol CProtocol {
                static func cf()
                var x: Int {
                    get
                    set
                }
            }

            extension C: CProtocol {
            }
            """,
            macros: macros
        )
    }

    func testGenericFunctionWithWhereClause() {
        assertMacroExpansion(
            """
            @InterfaceGen
            struct G {
                func map<T: Sequence>(_ t: T) -> [T.Element] where T.Element: Comparable { [] }
            }
            """,
            expandedSource: """
            struct G {
                func map<T: Sequence>(_ t: T) -> [T.Element] where T.Element: Comparable { [] }
            }

            protocol GProtocol {
                func map<T: Sequence>(_ t: T) -> [T.Element] where T.Element: Comparable
            }

            extension G: GProtocol {
            }
            """,
            macros: macros
        )
    }

    func testActorProducesActorProtocol() {
        assertMacroExpansion(
            """
            @InterfaceGen
            actor A {
                func ping() {}
                var v: Int
            }
            """,
            expandedSource: """
            actor A {
                func ping() {}
                var v: Int
            }

            protocol AProtocol: Actor {
                func ping()
                var v: Int {
                    get
                    set
                }
            }

            extension A: AProtocol {
            }
            """,
            macros: macros
        )
    }

    func testPublicTypeExcludesInternalMembers() {
        assertMacroExpansion(
            """
            @InterfaceGen
            public struct P {
                func i() {}
                public func p() {}
                internal var iv: Int
                public var pv: Int
            }
            """,
            expandedSource: """
            public struct P {
                func i() {}
                public func p() {}
                internal var iv: Int
                public var pv: Int
            }

            protocol PProtocol {
                func p()
                var pv: Int {
                    get
                    set
                }
            }

            extension P: PProtocol {
            }
            """,
            macros: macros
        )
    }

    func testInternalTypeIncludesInternalMembers() {
        assertMacroExpansion(
            """
            @InterfaceGen
            struct I {
                func i() {}
                public func p() {}
                var iv: Int
            }
            """,
            expandedSource: """
            struct I {
                func i() {}
                public func p() {}
                var iv: Int
            }

            protocol IProtocol {
                func i()
                func p()
                var iv: Int {
                    get
                    set
                }
            }

            extension I: IProtocol {
            }
            """,
            macros: macros
        )
    }

    func testEnumEmitsWarningAndNoPeers() {
        assertMacroExpansion(
            """
            @InterfaceGen
            enum E {
                case a
            }
            """,
            expandedSource: """
            enum E {
                case a
            }
            """,
            diagnostics: [
                DiagnosticSpec(message: "InterfaceGen does not support enums; no protocol generated", line: 1, column: 1, severity: .warning)
            ],
            macros: macros
        )
    }
}
