/// Renders `content(input)` in a scheduled node of its own, so reactive reads made while
/// building the content are tracked by (and re-run) this node alone.
struct _TrackedContent<Input, Content: MarkupContent & _Mountable>: __FunctionView {
    var input: Input
    var content: (Input) -> Content

    init(input: Input, content: @escaping (Input) -> Content) {
        self.input = input
        self.content = content
    }

    var body: Content { content(input) }

    static func __initializeDynamicProperties(_ view: inout Self, context: borrowing _ViewContext) {}
    static func __moveDynamicProperties(from old: inout Self, to view: inout Self) {}
}
