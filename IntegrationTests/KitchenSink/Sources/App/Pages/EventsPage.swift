import ElementaryUI

@View
struct EventsPage {
    var body: some View {
        DemoPage("Events") {
            CaseGrid {
                Group {
                    DemoCase("click", label: "onClick with MouseEvent") { ClickDemo() }
                    DemoCase("bind-text", label: "bindValue(String)") { BindTextDemo() }
                    DemoCase("bind-number", label: "bindValue(Double?)") { BindNumberDemo() }
                    DemoCase("bind-checked", label: "bindChecked") { BindCheckedDemo() }
                    DemoCase("on-input", label: "onInput") { OnInputDemo() }
                }
                Group {
                    DemoCase("key-down", label: "onKeyDown") { KeyDownDemo() }
                    DemoCase("global-key-down", label: "receive(GlobalDocument.onKeyDown)") { GlobalKeyDemo() }
                    DemoCase("drag", label: "onMouseDown / Move / Up") { DragDemo() }
                    DemoCase("animation-frame", label: "receive(onAnimationFrame)") { AnimationFrameDemo() }
                    DemoCase("svg-click", label: "SVG onClick") { SVGClickDemo() }
                }
            }
        }
    }
}

@View
struct ClickDemo {
    @State var clicks = 0
    @State var last = "none"

    var body: some View {
        div(.class("column")) {
            div(.class("click-target")) { "Click me" }
                .onClick { event in
                    clicks += 1
                    last = "\(Int(event.offsetX)),\(Int(event.offsetY))\(event.shiftKey ? " shift" : "")"
                }
            p {
                "clicks: "; output(.class("clicks")) { "\(clicks)" }
            }
            p {
                "last: "; output(.class("last")) { last }
            }
        }
    }
}

@View
struct BindTextDemo {
    @State var text = "Hello"

    var body: some View {
        div(.class("column")) {
            input(.type(.text)).bindValue($text)
            output { text }
            button { "Set from code" }.onClick { text = "Set" }
        }
    }
}

@View
struct BindNumberDemo {
    @State var number: Double? = 1.5

    var body: some View {
        div(.class("column")) {
            input(.type(.number)).bindValue($number)
            output { number.map { "\($0)" } ?? "nil" }
            button { "Set from code" }.onClick { number = 42 }
        }
    }
}

@View
struct BindCheckedDemo {
    @State var checked = true

    var body: some View {
        div(.class("column")) {
            input(.type(.checkbox)).bindChecked($checked)
            output { "\(checked)" }
            button { "Toggle from code" }.onClick { checked.toggle() }
        }
    }
}

@View
struct OnInputDemo {
    @State var log: [String] = []

    var body: some View {
        div(.class("column")) {
            input(.type(.text))
                .onInput { event in
                    log.append("\(event.data ?? "nil") -> \(event.targetValue ?? "nil")")
                }
            LogView(lines: log)
        }
    }
}

@View
struct KeyDownDemo {
    @State var keys: [String] = []

    var body: some View {
        div(.class("column")) {
            input(.type(.text))
                .onKeyDown { event in keys.append(event.key) }
            output { keys.joined(separator: " ") }
        }
    }
}

@View
struct GlobalKeyDemo {
    @State var isListening = true
    @State var last = "none"

    var body: some View {
        div(.class("column")) {
            button(.class("toggle")) { isListening ? "Stop listening" : "Listen" }
                .onClick { isListening.toggle() }
            if isListening {
                span { "listening" }
                    .receive(GlobalDocument.onKeyDown) { event in last = event.key }
            }
            p {
                "last key: "; output { last }
            }
        }
    }
}

@View
struct DragDemo {
    @State var isDragging = false
    @State var start = 0.0
    @State var startX = 0.0
    @State var x = 0.0

    var body: some View {
        div(.class("drag-track")) {
            div(.class("drag-handle")) {}
                .attributes(.style(["left": "\(x)px"]))
                .onMouseDown { event in
                    isDragging = true
                    start = event.clientX
                    startX = x
                }
        }
        .onMouseMove { event in
            guard isDragging else { return }
            // the button may have been released outside the track
            guard event.buttons & 1 != 0 else {
                isDragging = false
                return
            }
            x = min(140, max(0, startX + event.clientX - start))
        }
        .onMouseUp { _ in isDragging = false }
        output { "\(Int(x))" }
    }
}

@View
struct AnimationFrameDemo {
    @State var isRunning = false
    @State var frames = 0

    var body: some View {
        div(.class("column")) {
            button(.class("toggle")) { isRunning ? "Stop" : "Start" }
                .onClick { isRunning.toggle() }
            if isRunning {
                span { "running" }
                    .receive(onAnimationFrame) { _ in frames += 1 }
            }
            p {
                "frames: "; output { "\(frames)" }
            }
        }
    }
}

@View
struct SVGClickDemo {
    @State var clicks = 0

    var body: some View {
        SVG.svg(.width(80), .height(80), .viewBox(0, 0, 80, 80)) {
            SVG.circle(.cx(40), .cy(40), .r(25), .fill(clicks % 2 == 0 ? "#2a7ae3" : "#e3562a"))
                .onClick { clicks += 1 }
        }
        output { "\(clicks)" }
    }
}
