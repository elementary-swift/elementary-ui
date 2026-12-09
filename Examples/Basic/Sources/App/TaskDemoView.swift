import ElementaryUI

@View
struct TaskDemoView {
    @State var isShown = true
    @State var id = 0
    @State var log: [String] = []

    var body: some View {
        div {
            h3 { "task / task(id:)" }
            div(.style(["display": "flex", "gap": "8px"])) {
                button { "Change id (\(id))" }
                    .onClick { _ in id += 1 }
                button { isShown ? "Hide tasks" : "Show tasks" }
                    .onClick { _ in isShown.toggle() }
            }
            if isShown {
                p { "task" }
                    .task { await track("task") }
                p { "task(id: \(id))" }
                    .task(id: id) { await track("task(id: \(id))") }
            }
            pre { log.joined(separator: "\n") }
        }
    }

    func track(_ name: String) async {
        log.append("\(name) started")
        // never yields; ends when the task is cancelled
        let (stream, _) = AsyncStream<Void>.makeStream()
        for await _ in stream {}
        log.append("\(name) cancelled")
    }
}
