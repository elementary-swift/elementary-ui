import ElementaryUI

public func renderSamples() -> [String] {
    [Tree(depth: 2).render(), Pulse().render()]
}

public func renderAsyncSamples() async throws -> [String] {
    [try await Tree(depth: 2).renderAsync(), try await Pulse().renderAsync()]
}

@View
struct Tree {
    let depth: Int

    var body: some View {
        if depth > 0 {
            ul {
                ForEach([1, 2], id: { $0 }) { _ in
                    li { Tree(depth: depth - 1) }
                }
            }
        } else {
            p { "leaf" }
        }
    }
}

@View
struct Pulse {
    var body: some View {
        p { "content" }
            .phaseAnimator([false, true]) { content, phase in
                div(.class(phase ? "on" : "off")) { content }
            }
    }
}
