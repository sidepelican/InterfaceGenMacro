# InterfaceGen

Swift macros package that generates a protocol exposing only the public interface of a type. Annotate a type with `@InterfaceGen` to emit `<Type>Protocol` as a peer and make the type conform to it.

## Quick Start

```swift
import InterfaceGen

@InterfaceGen
struct MyStruct {
    func foo() -> Int { 42 }     // included
    var bar: String              // included
    private var baz: Int         // excluded
}
```

Generated peers:

```swift
protocol MyStructProtocol {
    func foo() -> Int
    var bar: String { get set }
}

extension MyStruct: MyStructProtocol {}
```

## Rules & Features
- Access control filtering:
  - public/open type: include only public/open members.
  - internal/package type: include everything except private/fileprivate.
- Actors: when the original type is `actor`, generated protocol inherits `Actor`.
- Enums: not supported — a warning is emitted, no protocol generated.

## Installation

Add to your `Package.swift`:

```swift
.package(url: "https://github.com/sidepelican/InterfaceGenMacro.git", from: "0.1.0"),
```

Then depend on `InterfaceGen` in your target and `import InterfaceGen` where you use `@InterfaceGen`.

## Notes
- This package was largely created with the help of generative AI.
