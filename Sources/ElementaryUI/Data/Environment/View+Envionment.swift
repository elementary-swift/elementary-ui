import Reactivity
import _UTF8Internals

public extension View {
    /// Sets an environment value for this view and its descendants.
    ///
    /// Use this modifier to provide values that descendant views can read using the
    /// `@Environment` property wrapper. The value is available to all views in the
    /// subtree.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// extension EnvironmentValues {
    ///     @Entry var theme: Theme = .light
    /// }
    ///
    /// @View
    /// struct App {
    ///     @State var currentTheme: Theme = .light
    ///
    ///     var body: some View {
    ///         ContentView()
    ///             .environment(#Key(\.theme), currentTheme)
    ///     }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - key: The key identifying the environment value to set.
    ///   - value: The value to set for the environment key.
    /// - Returns: A view that provides the environment value to its descendants.
    consuming func environment<V>(_ key: EnvironmentValues._Key<V>, _ value: V) -> some View<Tag> {
        modifier(_EnvironmentWritingModifier<V, Tag>(key: key, value: value, isEqual: nil))
    }

    /// Sets an environment value for this view and its descendants.
    ///
    /// This overload is optimized for `Equatable` values, enabling efficient updates
    /// when the value changes.
    ///
    /// - Parameters:
    ///   - key: The key identifying the environment value to set.
    ///   - value: The equatable value to set for the environment key.
    /// - Returns: A view that provides the environment value to its descendants.
    consuming func environment<V>(_ key: EnvironmentValues._Key<V>, _ value: V) -> some View<Tag>
    where V: Equatable {
        modifier(_EnvironmentWritingModifier<V, Tag>(key: key, value: value, isEqual: ==))
    }

    /// Sets a string environment value for this view and its descendants.
    ///
    /// This overload is optimized for `String` values, using UTF-8 comparison
    /// for efficient updates.
    ///
    /// - Parameters:
    ///   - key: The key identifying the environment value to set.
    ///   - value: The string value to set for the environment key.
    /// - Returns: A view that provides the environment value to its descendants.
    consuming func environment(_ key: EnvironmentValues._Key<String>, _ value: String) -> some View<Tag> {
        modifier(_EnvironmentWritingModifier<String, Tag>(key: key, value: value, isEqual: String.utf8Equals))
    }

    /// Sets an environment value for this view and its descendants.
    ///
    /// This overload is optimized for reference types that are also `Equatable`,
    /// using identity comparison for efficient updates.
    ///
    /// - Parameters:
    ///   - key: The key identifying the environment value to set.
    ///   - value: The reference value to set for the environment key.
    /// - Returns: A view that provides the environment value to its descendants.
    consuming func environment<V>(_ key: EnvironmentValues._Key<V>, _ value: V) -> some View<Tag>
    where V: Equatable & AnyObject {
        modifier(_EnvironmentWritingModifier<V, Tag>(key: key, value: value, isEqual: ===))
    }

    /// Sets an environment value for this view and its descendants.
    ///
    /// This overload is optimized for reference types, using identity comparison
    /// for efficient updates.
    ///
    /// - Parameters:
    ///   - key: The key identifying the environment value to set.
    ///   - value: The reference value to set for the environment key.
    /// - Returns: A view that provides the environment value to its descendants.
    consuming func environment<V>(_ key: EnvironmentValues._Key<V>, _ value: V) -> some View<Tag>
    where V: AnyObject {
        modifier(_EnvironmentWritingModifier<V, Tag>(key: key, value: value, isEqual: ===))
    }

    /// Sets a reactive object in the environment for this view and its descendants.
    ///
    /// Use this modifier to provide reactive objects (marked with `@Reactive`) to descendant
    /// views. The object can be accessed using `@Environment` and will automatically
    /// trigger updates when its reactive properties change.
    ///
    /// ## Usage
    ///
    /// ```swift
    /// @Reactive
    /// class AppState {
    ///     var user: User? = nil
    /// }
    ///
    /// @View
    /// struct App {
    ///     let state = AppState()
    ///
    ///     var body: some View {
    ///         ContentView()
    ///             .environment(state)
    ///     }
    /// }
    /// ```
    ///
    /// - Parameter object: The reactive object to provide in the environment.
    /// - Returns: A view that provides the reactive object to its descendants.
    consuming func environment<V: ReactiveObject>(_ object: V) -> some View<Tag> {
        modifier(_EnvironmentWritingModifier<V, Tag>(key: V.environmentKey, value: object, isEqual: ===))
    }
}

/// The mounted state of an environment modifier.
struct _EnvironmentState {
    let slot: EnvironmentSlot
}

struct _EnvironmentWritingModifier<V, Tag: HTMLTagDefinition>: ViewModifier {
    typealias _ResultTag = Tag
    typealias _MountedState = _EnvironmentState

    let key: EnvironmentValues._Key<V>
    let value: V
    let isEqual: ((V, V) -> Bool)?

    static func _makeNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        context: borrowing _ViewContext,
        ctx: inout _MountContext
    ) -> _StatefulNode<_EnvironmentState, Content._MountedNode> {
        var context = copy context
        let slot = EnvironmentSlot(modifier.value)
        context.environment.entries[modifier.key.propertyID] = slot

        return .init(state: _EnvironmentState(slot: slot), child: Content._makeNode(content, context: context, ctx: &ctx))
    }

    static func _patchNode<Content: _Mountable>(
        _ modifier: consuming Self,
        content: consuming Content,
        node: inout _StatefulNode<_EnvironmentState, Content._MountedNode>,
        tx: inout _TransactionContext
    ) {
        let slot = node.state.slot
        // Without an equality check, every new value counts as a change.
        let isUnchanged = modifier.isEqual?(slot.value[as: V.self], modifier.value) ?? false
        slot.value[as: V.self] = modifier.value
        if !isUnchanged {
            slot.invalidateDependents(&tx)
        }

        Content._patchNode(content, node: &node.child, tx: &tx)
    }
}

#if !hasFeature(Embedded)
extension _EnvironmentWritingModifier {
    static func _render<Content: MarkupContent, Renderer: _HTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) {
        let content = content
        _ServerRenderStore.withValue(modifier.value, for: modifier.key) {
            Content._render(content, into: &renderer, with: copy context)
        }
    }

    static func _render<Content: MarkupContent, Renderer: _AsyncHTMLRendering>(
        _ modifier: consuming Self,
        content: consuming Content,
        into renderer: inout Renderer,
        with context: consuming _RenderingContext
    ) async throws {
        let content = content
        try await _ServerRenderStore.withValue(modifier.value, for: modifier.key) {
            try await Content._render(content, into: &renderer, with: copy context)
        }
    }
}
#endif
