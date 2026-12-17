import ElementaryUI

@View
struct StructurePage {
    var body: some View {
        DemoPage("Structure") {
            CaseGrid {
                Group {
                    DemoCase("if-else", label: "if / else swaps element types") { IfElseDemo() }
                    DemoCase("switch", label: "switch over three cases") { SwitchDemo() }
                    DemoCase("optional", label: "if let") { OptionalDemo() }
                    DemoCase("group", label: "Group inserts siblings in place") { GroupDemo() }
                }
                Group {
                    DemoCase("foreach-keyed", label: "keyed ForEach keeps item state") { KeyedForEachDemo() }
                    DemoCase("foreach-range", label: "ForEach over a range") { RangeForEachDemo() }
                    DemoCase("foreach-nested", label: "nested ForEach") { NestedForEachDemo() }
                    DemoCase("id-reset", label: ".id() resets state") { IDResetDemo() }
                    DemoCase("any-view", label: "AnyView") { AnyViewDemo() }
                }
            }
        }
    }
}

@View
struct IfElseDemo {
    @State var flag = true

    var body: some View {
        div(.class("column")) {
            button { "Toggle" }.onClick { flag.toggle() }
            div(.class("output")) {
                if flag {
                    b { "bold" }
                } else {
                    i { "italic" }
                }
            }
        }
    }
}

@View
struct SwitchDemo {
    enum Mode: Equatable { case a, b, c }
    @State var mode = Mode.a

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button { "A" }.onClick { mode = .a }
                button { "B" }.onClick { mode = .b }
                button { "C" }.onClick { mode = .c }
            }
            div(.class("output")) {
                switch mode {
                case .a: span { "case a" }
                case .b: b { "case b" }
                case .c: Counter(count: 0)
                }
            }
        }
    }
}

@View
struct OptionalDemo {
    @State var name: String? = nil

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button { "Set" }.onClick { name = "Ada" }
                button { "Clear" }.onClick { name = nil }
            }
            div(.class("output")) {
                "before "
                if let name {
                    b { name }
                }
                " after"
            }
        }
    }
}

@View
struct GroupDemo {
    @State var isShown = false

    var body: some View {
        div(.class("column")) {
            button { "Toggle" }.onClick { isShown.toggle() }
            div(.class("output")) {
                span { "first" }
                if isShown {
                    Group {
                        span { "a" }
                        span { "b" }
                    }
                }
                span { "last" }
            }
        }
    }
}

@View
struct KeyedForEachDemo {
    @State var items: [Int] = [1, 2]
    @State var next = 3

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button { "Prepend" }.onClick {
                    items.insert(next, at: 0); next += 1
                }
                button { "Append" }.onClick {
                    items.append(next); next += 1
                }
                button { "Reverse" }.onClick { items.reverse() }
            }
            div(.class("column")) {
                ForEach(items, id: { $0 }) { item in
                    div(.class("row item"), .custom(name: "data-item", value: "\(item)")) {
                        b { "#\(item)" }
                        Counter(count: 0)
                        button(.class("remove")) { "×" }
                            .onClick { items.removeAll { $0 == item } }
                    }
                }
            }
        }
    }
}

@View
struct RangeForEachDemo {
    @State var count = 2

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button { "+" }.onClick { count += 1 }
                button { "-" }.onClick { count = max(0, count - 1) }
            }
            div(.class("output")) {
                ForEach(0..<count) { index in
                    span(.class("item")) { "\(index)" }
                }
            }
        }
    }
}

@View
struct NestedForEachDemo {
    @State var size = 2

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button { "Grow" }.onClick { size += 1 }
                button { "Shrink" }.onClick { size = max(1, size - 1) }
            }
            div(.class("column")) {
                ForEach(0..<size) { row in
                    div(.class("row grid-row")) {
                        ForEach(0..<size) { column in
                            span(.class("cell")) { "\(row)\(column)" }
                        }
                    }
                }
            }
        }
    }
}

@View
struct IDResetDemo {
    @State var generation = 0

    var body: some View {
        div(.class("column")) {
            button(.class("reset")) { "Reset (\(generation))" }.onClick { generation += 1 }
            Counter(count: 0).id(generation)
        }
    }
}

@View
struct AnyViewDemo {
    @State var showsCounter = true
    @State var renders = 0

    var content: AnyView {
        if showsCounter {
            AnyView(Counter(count: 10))
        } else {
            AnyView(span(.class("label")) { "Label \(renders)" })
        }
    }

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button(.class("rerender")) { "Re-render (\(renders))" }
                    .onClick { renders += 1 }
                button(.class("switch")) { showsCounter ? "Switch to label" : "Switch to counter" }
                    .onClick { showsCounter.toggle() }
            }
            div(.class("output")) { content }
        }
    }
}

@View
struct Counter {
    @State var count: Int = 0

    var body: some View {
        span(.class("counter")) {
            button(.class("decrement")) { "-" }
                .onClick { count -= 1 }
            output { "\(count)" }
            button(.class("increment")) { "+" }
                .onClick { count += 1 }
        }
    }
}
