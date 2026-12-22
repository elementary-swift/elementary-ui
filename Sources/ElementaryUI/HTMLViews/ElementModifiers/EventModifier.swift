public protocol _DOMEventConfig {
    static var name: String { get }
}

public protocol _DOMEventHandlerConfig: _DOMEventConfig {
    associatedtype Event: _TypedDOMEvent
}

final class EventHandlerModifier<Config: _DOMEventHandlerConfig>: DOMElementModifier {
    typealias Value = (Config.Event) -> Void

    let upstream: EventHandlerModifier?

    private var value: Value

    init(value: consuming @escaping Value, upstream: borrowing DOMElementModifiers, ctx: inout _MountContext) {
        self.value = value
        self.upstream = upstream[EventHandlerModifier.key]
    }

    func updateValue(_ value: consuming @escaping Value, _ tx: inout _TransactionContext) {
        self.value = value
    }

    func mount(_ node: DOM.Node, _ ctx: inout _MountContext) {
        logTrace("mounting event modifier")
        let instance = MountedInstance(node, self, &ctx)
        ctx.registerUnmount(instance)
    }

    func handleEvent(_ event: DOM.Event) {
        guard let event = Config.Event(raw: event) else {
            logWarning("Unexpected event type for \(Config.name)")
            return
        }

        value(event)
        upstream?.value(event)
    }
}

extension EventHandlerModifier {
    final class MountedInstance: Unmountable {
        private var sink: DOM.EventSink?

        init(_ node: DOM.Node, _ modifier: EventHandlerModifier, _ ctx: inout _MountContext) {
            let sink = ctx.dom.makeEventSink { [modifier] event in
                modifier.handleEvent(event)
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

    let upstream: EventActionModifier?
    private var value: Value

    init(value: consuming @escaping Value, upstream: borrowing DOMElementModifiers, ctx: inout _MountContext) {
        self.value = value
        self.upstream = upstream[EventActionModifier.key]
    }

    func updateValue(_ value: consuming @escaping Value, _ tx: inout _TransactionContext) {
        self.value = value
    }

    func mount(_ node: DOM.Node, _ ctx: inout _MountContext) {
        logTrace("mounting event action modifier")
        let instance = MountedInstance(node, self, &ctx)
        ctx.registerUnmount(instance)
    }

    func handleEvent() {
        value()
        upstream?.value()
    }
}

extension EventActionModifier {
    final class MountedInstance: Unmountable {
        private var sink: DOM.EventSink?

        init(_ node: DOM.Node, _ modifier: EventActionModifier, _ ctx: inout _MountContext) {
            let sink = ctx.dom.makeEventSink { [modifier] in
                modifier.handleEvent()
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
