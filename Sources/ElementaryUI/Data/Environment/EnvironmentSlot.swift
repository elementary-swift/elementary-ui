/// The value one environment modifier provides, and the views that depend on it.
final class EnvironmentSlot: DependencyNode {
    var value: UniqueAny

    init<V>(_ value: V) {
        self.value = UniqueAny(value)
        super.init()
    }
}
