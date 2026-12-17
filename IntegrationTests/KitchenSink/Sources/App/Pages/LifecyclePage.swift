import ElementaryUI
import Reactivity

@View
struct LifecyclePage {
    var body: some View {
        DemoPage("Lifecycle") {
            CaseGrid {
                DemoCase("appear", label: "onAppear / onDisappear") { AppearDemo() }
                DemoCase("appear-nested", label: "nested onAppear / onDisappear order") { NestedAppearDemo() }
                DemoCase("task", label: "task cancels on removal") { TaskDemo() }
                DemoCase("task-id", label: "task(id:) restarts on id change") { TaskIDDemo() }
            }
        }
    }
}

@Reactive
final class Log {
    var lines: [String] = []
}

@View
struct AppearDemo {
    @State var isShown = true
    @State var log: [String] = []

    var body: some View {
        div(.class("column")) {
            button(.class("toggle")) { isShown ? "Hide" : "Show" }
                .onClick { isShown.toggle() }
            if isShown {
                p { "child" }
                    .onAppear { log.append("appear") }
                    .onDisappear { log.append("disappear") }
            }
            LogView(lines: log)
        }
    }
}

@View
struct NestedAppearDemo {
    @State var isShown = false
    @State var log = Log()

    var body: some View {
        div(.class("column")) {
            button(.class("toggle")) { isShown ? "Hide" : "Show" }
                .onClick { isShown.toggle() }
            if isShown {
                div {
                    p { "child" }
                        .onAppear { log.lines.append("child appear") }
                        .onDisappear { log.lines.append("child disappear") }
                }
                .onAppear { log.lines.append("parent appear") }
                .onDisappear { log.lines.append("parent disappear") }
            }
            LogView(lines: log.lines)
        }
    }
}

@View
struct TaskDemo {
    @State var isShown = true
    @State var log: [String] = []

    var body: some View {
        div(.class("column")) {
            button(.class("toggle")) { isShown ? "Hide" : "Show" }
                .onClick { isShown.toggle() }
            if isShown {
                p { "task" }
                    .task { await waitForCancellation("task", log: $log) }
            }
            LogView(lines: log)
        }
    }
}

@View
struct TaskIDDemo {
    @State var id = 0
    @State var log: [String] = []

    var body: some View {
        div(.class("column")) {
            button(.class("change-id")) { "Change id (\(id))" }
                .onClick { id += 1 }
            p { "task(id: \(id))" }
                .task(id: id) { await waitForCancellation("id \(id)", log: $log) }
            LogView(lines: log)
        }
    }
}

func waitForCancellation(_ name: String, log: Binding<[String]>) async {
    log.wrappedValue.append("\(name) started")
    // never yields; ends when the task is cancelled
    let (stream, _) = AsyncStream<Void>.makeStream()
    for await _ in stream {}
    log.wrappedValue.append("\(name) cancelled")
}
