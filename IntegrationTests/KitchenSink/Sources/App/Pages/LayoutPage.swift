import ElementaryUI

@View
struct LayoutPage {
    var body: some View {
        DemoPage("Layout") {
            CaseGrid {
                DemoCase("insert-middle", label: "animateContainerLayout, insert in the middle") { InsertMiddleDemo() }
                DemoCase("keyed-list", label: "animateContainerLayout, keyed list") { AnimatedListDemo() }
                DemoCase("keyed-list-static", label: "leaving items, no positioned ancestor") { LeavingListDemo(scrolls: false) }
                DemoCase("keyed-list-scrolled", label: "leaving items, scrolled container") { LeavingListDemo(scrolls: true) }
                DemoCase("keyed-list-transformed", label: "leaving items, static transformed body") { LeavingListDemo(scrolls: false) }
                DemoCase("container-size", label: "animateContainerSize: true / false") { ContainerSizeDemo() }
                DemoCase("range-transitions", label: "ForEach rows with transitions") { RangeTransitionsDemo() }
            }
        }
    }
}

@View
struct InsertMiddleDemo {
    @State var isVisible: Bool = false

    var body: some View {
        div(.class("column")) {
            button { "Toggle" }
                .onClick {
                    withAnimation(.snappy(duration: 1)) {
                        isVisible.toggle()
                    }
                }
            div(.class("row")) {
                span { "start" }
                if isVisible {
                    span(.class("middle")) { "middle" }
                        .transition(.opacity)
                }
                span(.class("end")) { "end" }
            }
            .animateContainerLayout()
        }
    }
}

@View
struct AnimatedListDemo {
    @State var items: [Int] = [1, 2, 3]
    @State var next = 4

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button { "Add" }
                    .onClick {
                        withAnimation { items.insert(next, at: 0) }
                        next += 1
                    }
                button { "Reverse" }.onClick { withAnimation { items.reverse() } }
                button { "Shuffle" }.onClick { withAnimation { items.shuffle() } }
            }
            div(.class("column")) {
                ForEach(items, id: { $0 }) { item in
                    div(.class("row item"), .custom(name: "data-item", value: "\(item)")) {
                        b { "#\(item)" }
                        Counter(count: 0)
                        button(.class("remove")) { "×" }
                            .onClick { withAnimation(.linear(duration: 0.5)) { items.removeAll { $0 == item } } }
                    }
                }
                .transition(.opacity)
            }
            .animateContainerLayout()
        }
    }
}

@View
struct LeavingListDemo {
    let scrolls: Bool
    @State var items: [Int] = Array(1...8)

    var body: some View {
        div(.class(scrolls ? "column scroll-list" : "column")) {
            ForEach(items, id: { $0 }) { item in
                div(.class("row item"), .custom(name: "data-item", value: "\(item)")) {
                    b { "#\(item)" }
                    button(.class("remove")) { "×" }
                        .onClick { withAnimation(.linear(duration: 0.5)) { items.removeAll { $0 == item } } }
                }
            }
            .transition(.opacity)
        }
        .animateContainerLayout()
    }
}

@View
struct ContainerSizeDemo {
    @State var bars: [Int] = [1]
    @State var next = 2

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button { "Add" }
                    .onClick {
                        withAnimation(.linear(duration: 1)) { bars.insert(next, at: 0) }
                        next += 1
                    }
                button { "Remove" }
                    .onClick {
                        guard !bars.isEmpty else { return }
                        withAnimation(.linear(duration: 1)) { _ = bars.removeFirst() }
                    }
            }
            div(.class("row top")) {
                div(.class("size-box animated")) { Bars(bars: bars) }
                    .animateContainerLayout()
                div(.class("size-box static")) { Bars(bars: bars) }
                    .animateContainerLayout(animateContainerSize: false)
            }
        }
    }
}

@View
struct Bars {
    let bars: [Int]

    var body: some View {
        ForEach(bars, id: { $0 }) { bar in
            div(.class("bar")) { "\(bar)" }
        }
        // in from the top, out to the top
        .transition(.asymmetric(insertion: .push(from: .top), removal: .push(from: .bottom)))
    }
}

@View
struct RangeTransitionsDemo {
    @State var count = 1

    var body: some View {
        div(.class("column")) {
            div(.class("row")) {
                button { "Add" }.onClick { count += 1 }
                button { "Remove" }.onClick { count = max(0, count - 1) }
            }
            ForEach(0..<count) { index in
                span(.class("item")) { "row \(index)" }
            }
            .transition(.opacity.animation(.bouncy))
        }
    }
}
