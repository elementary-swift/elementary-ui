/// Gives `content(input)` its own node, so its reactive reads re-run only it.
struct _TrackedContent<Input, Content: MarkupContent & _Mountable>: __FunctionView {
    var input: Input
    var content: (Input) -> Content

    init(input: Input, content: @escaping (Input) -> Content) {
        self.input = input
        self.content = content
    }

    var body: Content { content(input) }

    static func __initializeDynamicProperties(_ view: inout Self, context: inout _DynamicPropertyContext) {}
    static func __moveDynamicProperties(from old: inout Self, to view: inout Self) {}
}
