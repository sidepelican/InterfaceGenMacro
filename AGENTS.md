# Repository Guidelines

## Project Structure & Module Organization
- Root: `Package.swift`
- Sources:
  - `Sources/InterfaceGen/` — Public API surface (`@InterfaceGen` macro declaration).
  - `Sources/InterfaceGenMacros/` — Macro implementation and compiler plugin.
- Tests:
  - `Tests/InterfaceGenTests/` — XCTest + SwiftSyntaxMacrosTestSupport macro tests.

## Build, Test, and Development Commands
- Build package:
  - `swift build` — Compiles library and macro plugin.
- Run tests:
  - `swift test` — Executes XCTest macro expansion tests.
- Tip (restricted runners only):
  - `CLANG_MODULE_CACHE_PATH=.build/clang-module-cache swift test` to avoid home-cache writes.

## Coding Style & Naming Conventions
- Language: Swift 6. Prefer standard Swift API design guidelines.
- Indentation: 4 spaces; keep lines readable (<120 cols when practical).
- Macro naming: attribute `@InterfaceGen`; generated protocol name is suffixed with `Protocol` (e.g., `MyTypeProtocol`).
- Do not add license headers or unrelated refactors.

## Testing Guidelines
- Frameworks: XCTest + `SwiftSyntaxMacrosTestSupport`.
- What to test: macro expansions for
  - access control filtering, `private(set)`, `static`/`mutating`, generics/where, actor (`: Actor`), enum warning.
- Add tests under `Tests/InterfaceGenTests/` with clear, minimal examples using `assertMacroExpansion`.

## Security & Configuration Tips
- No secrets or network calls at runtime; network is only used by SwiftPM to resolve dependencies.
