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
        await suspendUntilCancelled()
        log.append("\(name) cancelled")
    }
}

// Task.sleep is unavailable in Embedded Swift.
private func suspendUntilCancelled() async {
    final class Suspension {
        var continuation: UnsafeContinuation<Void, Never>?
        var isCancelled = false
    }

    let suspension = Suspension()
    await withTaskCancellationHandler {
        await withUnsafeContinuation { continuation in
            if suspension.isCancelled {
                continuation.resume()
            } else {
                suspension.continuation = continuation
            }
        }
    } onCancel: {
        suspension.isCancelled = true
        suspension.continuation?.resume()
        suspension.continuation = nil
    }
}
