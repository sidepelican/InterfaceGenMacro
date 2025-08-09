import InterfaceGen

@InterfaceGen
struct Demo: DemoProtocol {
    var counter: Int
    init(counter: Int) {
        self.counter = counter
    }

    func value() -> Int { counter }
    mutating func increment() { counter += 1 }

    private var hidden: String = "secret"
}

var demo: any DemoProtocol = Demo(counter: 41)
print("value:", demo.value())
demo.increment()
print("value:", demo.value())
demo.counter = 0
print("value:", demo.value())
