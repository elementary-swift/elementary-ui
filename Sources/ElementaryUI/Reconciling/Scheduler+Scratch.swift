import BasicContainers

extension Scheduler {
    /// Buffers reused across updates; see ``ScratchBuffer``.
    final class ScratchStorage {
        private var mount = MountBuffers()
        private var layoutEntries = ScratchBuffer<LayoutPass.Entry>(minimumCapacity: 16)
        private var diffEngine: KeyedDiffEngine = .init()

        func withMountBuffers<R: ~Copyable>(_ body: (inout MountBuffers) -> R) -> R {
            let result = body(&mount)
            assert(mount.layoutNodes.isEmpty && mount.registrations.isEmpty, "mount left elements without an owner")
            return result
        }

        func withLayoutEntries(_ body: (inout ScratchBuffer<LayoutPass.Entry>) -> Void) {
            body(&layoutEntries)
            assert(layoutEntries.isEmpty, "layout pass left entries")
        }

        func withDiffEngine<R: ~Copyable>(_ body: (inout KeyedDiffEngine) -> R) -> R {
            body(&diffEngine)
        }
    }
}

/// What a mount and all mounts nested in it collect into.
struct MountBuffers: ~Copyable {
    var layoutNodes = ScratchBuffer<LayoutNode>(minimumCapacity: 16)
    var registrations = ScratchBuffer<SlotRegistration>(minimumCapacity: 16)
}
