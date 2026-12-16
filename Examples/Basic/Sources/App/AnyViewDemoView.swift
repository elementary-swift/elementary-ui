import ElementaryUI

@View
struct AnyViewDemoView {
    @State var showsCounter = true
    @State var renders = 0

    var content: AnyView {
        if showsCounter {
            AnyView(Counter(count: 10).transition(.opacity))
        } else {
            AnyView(AnyViewLabel(text: "Label \(renders)").transition(.opacity))
        }
    }

    var body: some View {
        div {
            h3 { "AnyView" }
            div(.style(["display": "flex", "gap": "8px"])) {
                button { "Re-render (\(renders))" }
                    .onClick { _ in renders += 1 }
                button { showsCounter ? "Switch to label" : "Switch to counter" }
                    .onClick { _ in
                        withAnimation(.linear(duration: 1)) {
                            showsCounter.toggle()
                        }
                    }
            }
            div(.style(["display": "flex", "flex-direction": "column", "border": "1px solid green", "min-height": "40px"])) {
                content
                    .transition(.opacity)
            }
        }
    }
}

@View
struct AnyViewLabel {
    var text: String

    var body: some View {
        span { text }
            .onAppear { print("AnyViewLabel mounted") }
            .onDisappear { print("AnyViewLabel unmounted") }
    }
}
