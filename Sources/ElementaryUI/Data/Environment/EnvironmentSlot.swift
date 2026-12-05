import _ThreadLocal

/// The value one environment modifier provides, and the views that depend on it.
final class EnvironmentSlot: DependencyNode {
    var value: UniqueAny

    init<V>(_ value: V) {
        self.value = UniqueAny(value)
        super.init()
    }
}

/// Records the environment slots that `@Environment` properties load while a function view
/// mounts, for the function to depend on (see ``_MountContext/loadEnvironment(_:)``).
///
/// Loading outside of that, as in server rendering, records nothing.
enum EnvironmentLoads {
    /// The scratch storage of the scheduler mounting the view.
    nonisolated(unsafe) static var recorder = ThreadLocalSlot()

    static func record(_ slot: EnvironmentSlot) {
        guard let scratch = recorder.value else { return }
        Unmanaged<Scheduler.ScratchStorage>.fromOpaque(scratch).takeUnretainedValue().environmentLoads.append(slot)
    }
}
