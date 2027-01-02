import BasicContainers

extension Scheduler {
    /// Buffers reused across updates: once they have grown, collecting does not allocate.
    final class ScratchStorage {
        private var mount = MountBuffers()
        private var layoutEntries = UniqueArray<LayoutPass.Entry>(minimumCapacity: 16)
        private var diffEngine: KeyedDiffEngine = .init()

        func withMountBuffers<R: ~Copyable>(_ body: (inout MountBuffers) -> R) -> R {
            let result = body(&mount)
            assert(mount.layoutNodes.isEmpty && mount.registrations.isEmpty, "mount left elements without an owner")
            return result
        }

        func withLayoutEntries(_ body: (inout UniqueArray<LayoutPass.Entry>) -> Void) {
            body(&layoutEntries)
            assert(layoutEntries.isEmpty, "layout pass left entries")
        }

        func withDiffEngine<R: ~Copyable>(_ body: (inout KeyedDiffEngine) -> R) -> R {
            body(&diffEngine)
        }
    }
}

/// What a mount and all mounts nested in it collect into. Each takes only what was
/// appended since it started.
struct MountBuffers: ~Copyable {
    var layoutNodes = UniqueArray<LayoutNode>(minimumCapacity: 16)
    var registrations = UniqueArray<SlotRegistration>(minimumCapacity: 16)
}
