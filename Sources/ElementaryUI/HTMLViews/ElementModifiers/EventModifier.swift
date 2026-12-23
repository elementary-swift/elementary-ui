public protocol _DOMEventConfig {
    static var name: String { get }
}

public protocol _DOMEventHandlerConfig: _DOMEventConfig {
    associatedtype Event: _TypedDOMEvent
}

final class EventHandlerModifier<Config: _DOMEventHandlerConfig>: DOMElementModifier {
    typealias Value = (Config.Event) -> Void

    private var value: Value

    init(value: consuming @escaping Value) {
        self.value = value
    }

    func updateValue(_ value: consuming @escaping Value, _ tx: inout _TransactionContext) {
        self.value = value
    }

    func mount(_ node: DOM.Node, in modifiers: borrowing DOMElementModifiers, _ ctx: inout _MountContext) {
        logTrace("mounting event modifier")
        let instance = MountedInstance(node, modifiers[EventHandlerModifier.key], &ctx)
        ctx.registerUnmount(instance)
    }

    private static func handleEvent(_ event: DOM.Event, _ handlers: [EventHandlerModifier]) {
        guard let event = Config.Event(raw: event) else {
            logWarning("Unexpected event type for \(Config.name)")
            return
        }

        for handler in handlers.reversed() {
            handler.value(event)
        }
    }
}

extension EventHandlerModifier {
    final class MountedInstance: Unmountable {
        private var sink: DOM.EventSink?

        init(_ node: DOM.Node, _ handlers: [EventHandlerModifier], _ ctx: inout _MountContext) {
            let sink = ctx.dom.makeEventSink { event in
                EventHandlerModifier.handleEvent(event, handlers)
            }

            ctx.dom.addEventListener(node, event: Config.name, sink: sink)
            self.sink = consume sink
        }

        func unmount(_ context: inout _CommitContext) {
            // releases the JS listener callback
            sink = nil
        }
    }
}

// Keep no-argument handlers separate from EventHandlerModifier so they do not
// materialize DOM.Event or pull typed-event conversion code into the Wasm binary.
final class EventActionModifier<Config: _DOMEventConfig>: DOMElementModifier {
    typealias Value = () -> Void

    private var value: Value

    init(value: consuming @escaping Value) {
        self.value = value
    }

    func updateValue(_ value: consuming @escaping Value, _ tx: inout _TransactionContext) {
        self.value = value
    }

    func mount(_ node: DOM.Node, in modifiers: borrowing DOMElementModifiers, _ ctx: inout _MountContext) {
        logTrace("mounting event action modifier")
        let instance = MountedInstance(node, modifiers[EventActionModifier.key], &ctx)
        ctx.registerUnmount(instance)
    }
}

extension EventActionModifier {
    final class MountedInstance: Unmountable {
        private var sink: DOM.EventSink?

        init(_ node: DOM.Node, _ handlers: [EventActionModifier], _ ctx: inout _MountContext) {
            let sink = ctx.dom.makeEventSink {
                for handler in handlers.reversed() {
                    handler.value()
                }
            }

            ctx.dom.addEventListener(node, event: Config.name, sink: sink)
            self.sink = consume sink
        }

        func unmount(_ context: inout _CommitContext) {
            // releases the JS listener callback
            sink = nil
        }
    }
}
