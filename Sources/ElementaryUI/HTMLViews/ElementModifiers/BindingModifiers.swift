import _UTF8Internals

final class BindingModifier<Configuration>: DependencyNode, DOMElementModifier where Configuration: BindingConfiguration {
    typealias Value = Binding<Configuration.Value>

    private var binding: Value

    init(value: consuming Value) {
        self.binding = value
    }

    func updateValue(_ value: consuming Value, _ tx: inout _TransactionContext) {
        self.binding = value
        invalidateDependents(&tx)
    }

    static func mount(_ modifiers: ModifierStack<BindingModifier>, on node: DOM.Node, _ ctx: inout _MountContext) {
        ctx.registerUnmount(MountedInstance(on: node, modifier: modifiers.innermost, &ctx))
    }

    static func serverAttributes(for value: Value) -> _AttributeStorage {
        Configuration.serverAttributes(value.wrappedValue)
    }
}

extension BindingModifier {
    /// Keeps the property of one element in sync with the binding.
    final class MountedInstance: DependencyNode, Unmountable {
        private let modifier: BindingModifier
        private let accessor: DOM.PropertyAccessor
        private var sink: DOM.EventSink?
        /// What the element shows, or will once the pending commit has run.
        private var lastValue: Configuration.Value
        private var isDirty = true

        init(on node: DOM.Node, modifier: BindingModifier, _ ctx: inout _MountContext) {
            self.modifier = modifier
            self.accessor = ctx.dom.makePropertyAccessor(node, name: Configuration.propertyName)
            self.lastValue = modifier.binding.wrappedValue
            super.init()
            ctx.addDependency(of: self, on: modifier)

            let sink = ctx.dom.makeEventSink { [self] in readElement() }
            ctx.dom.addEventListener(node, event: Configuration.eventName, sink: sink)
            self.sink = consume sink

            // NOTE: we want to set the initial value - but we need to make sure that all
            // attributes are set before we do so - value properties in the DOM depend on attributes
            ctx.scheduler.addCommitAction(updateDOMNode)
        }

        override func invalidate(_ tx: inout _TransactionContext) {
            let value = modifier.binding.wrappedValue
            guard !Configuration.equals(value, lastValue) else { return }
            lastValue = value

            guard !isDirty else { return }
            isDirty = true
            tx.scheduler.addCommitAction(updateDOMNode)
        }

        private func readElement() {
            guard let property = accessor.get(), let value = Configuration.readValue(property) else {
                logWarning("Unexpected property value read from accessor")
                return
            }

            lastValue = value
            modifier.binding.wrappedValue = value
        }

        private func updateDOMNode(_ context: inout _CommitContext) {
            isDirty = false
            guard let value = Configuration.writeValue(lastValue) else {
                logWarning("Cannot set value \(lastValue) to the DOM")
                return
            }

            logTrace("setting value \(value) to accessor")
            accessor.set(value)
        }

        func unmount(_ context: inout _CommitContext) {
            // releases the JS listener callback
            sink = nil
        }
    }
}

protocol BindingConfiguration {
    associatedtype Value
    static var propertyName: String { get }
    static var eventName: String { get }
    static func readValue(_ jsValue: DOM.PropertyValue) -> Value?
    static func writeValue(_ value: Value) -> DOM.PropertyValue?
    static func equals(_ lhs: Value, _ rhs: Value) -> Bool
    /// The attributes that show the initial value before the element is mounted.
    static func serverAttributes(_ value: Value) -> _AttributeStorage
}

extension BindingConfiguration where Value == String {
    static func equals(_ lhs: Value, _ rhs: Value) -> Bool {
        lhs.utf8Equals(rhs)
    }
}

extension BindingConfiguration where Value: Equatable {
    static func equals(_ lhs: Value, _ rhs: Value) -> Bool {
        lhs == rhs
    }
}

extension BindingConfiguration where Value == Double {
    static func equals(_ lhs: Value, _ rhs: Value) -> Bool {
        // a bit hacky, but this is to avoid unnecessary updates when the value is NaN
        guard !(lhs.isNaN && rhs.isNaN) else { return true }
        return lhs == rhs
    }
}

struct TextBindingConfiguration: BindingConfiguration {
    typealias Value = String
    static var propertyName: String { "value" }
    static var eventName: String { "input" }
    static func readValue(_ jsValue: DOM.PropertyValue) -> Value? {
        switch jsValue {
        case let .string(value):
            return value
        default:
            return nil
        }
    }
    static func writeValue(_ value: Value) -> DOM.PropertyValue? {
        .string(value)
    }
    static func serverAttributes(_ value: Value) -> _AttributeStorage {
        .init(HTMLAttribute<HTMLTag.input>.value(value))
    }
}

struct NumberBindingConfiguration: BindingConfiguration {
    typealias Value = Double?
    static var propertyName: String { "valueAsNumber" }
    static var eventName: String { "input" }
    static func readValue(_ jsValue: DOM.PropertyValue) -> Value? {
        switch jsValue {
        case let .number(value):
            value.isNaN ? nil : value
        default:
            nil
        }
    }
    static func writeValue(_ value: Value) -> DOM.PropertyValue? {
        guard let value, !value.isNaN else {
            return .undefined
        }

        return .number(value)
    }
    static func serverAttributes(_ value: Value) -> _AttributeStorage {
        guard let value, value.isFinite else { return .none }
        // matches how the browser formats valueAsNumber (3 instead of 3.0)
        if value == value.rounded(), abs(value) < 1e15 {
            return .init(HTMLAttribute<HTMLTag.input>.value(String(Int(value))))
        }
        return .init(HTMLAttribute<HTMLTag.input>.value("\(value)"))
    }
}

struct CheckboxBindingConfiguration: BindingConfiguration {
    typealias Value = Bool
    static var propertyName: String { "checked" }
    static var eventName: String { "change" }
    static func readValue(_ jsValue: DOM.PropertyValue) -> Value? {
        switch jsValue {
        case let .boolean(value):
            return value
        default:
            return nil
        }
    }
    static func writeValue(_ value: Value) -> DOM.PropertyValue? {
        .boolean(value)
    }
    static func serverAttributes(_ value: Value) -> _AttributeStorage {
        value ? .init(HTMLAttribute<HTMLTag.input>.checked) : .none
    }
}
