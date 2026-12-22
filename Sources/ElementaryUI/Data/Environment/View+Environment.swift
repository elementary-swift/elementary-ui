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
        contextModifier(EnvironmentContextModifier<V>(key: key, value: value, isEqual: nil))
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
        contextModifier(EnvironmentContextModifier<V>(key: key, value: value, isEqual: ==))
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
        contextModifier(EnvironmentContextModifier<String>(key: key, value: value, isEqual: String.utf8Equals))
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
        contextModifier(EnvironmentContextModifier<V>(key: key, value: value, isEqual: ===))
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
        contextModifier(EnvironmentContextModifier<V>(key: key, value: value, isEqual: ===))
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
        contextModifier(EnvironmentContextModifier<V>(key: V.environmentKey, value: object, isEqual: ===))
    }
}

struct EnvironmentContextModifier<V>: ContextModifier {
    typealias MountedState = EnvironmentSlot

    let key: EnvironmentValues._Key<V>
    let value: V
    let isEqual: ((V, V) -> Bool)?

    static func apply(
        _ modifier: consuming Self,
        to context: inout _ViewContext,
        ctx: inout _MountContext
    ) -> MountedState {
        let slot = EnvironmentSlot(modifier.value)
        context.environment.entries[modifier.key.propertyID] = slot
        return slot
    }

    static func update(
        _ modifier: consuming Self,
        state: inout MountedState,
        tx: inout _TransactionContext
    ) {
        // Without an equality check, every new value counts as a change.
        let isUnchanged = modifier.isEqual?(state.value[as: V.self], modifier.value) ?? false
        state.value[as: V.self] = modifier.value
        if !isUnchanged {
            state.invalidateDependents(&tx)
        }
    }
}

#if !hasFeature(Embedded)
extension EnvironmentContextModifier {
    static func render<Content: MarkupContent, Renderer: _HTMLRendering>(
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

    static func render<Content: MarkupContent, Renderer: _AsyncHTMLRendering>(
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
