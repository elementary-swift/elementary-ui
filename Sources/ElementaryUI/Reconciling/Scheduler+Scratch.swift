import BasicContainers

extension Scheduler {
    /// Buffers reused across updates; see ``ScratchFrame``.
    final class ScratchStorage {
        private var mount = MountBuffers()
        private var layoutEntries = ScratchBuffer<LayoutPass.Entry>(minimumCapacity: 16)
        private var diffEngine: KeyedDiffEngine = .init()
        /// See ``EnvironmentLoads``.
        var environmentLoads = UniqueArray<EnvironmentSlot>()

        func withMountFrames<R: ~Copyable>(
            _ body: (consuming ScratchFrame<LayoutNode>, consuming ScratchFrame<SlotRegistration>) -> R
        ) -> R {
            mount.withFrames(body)
        }

        func withLayoutEntryFrame<R: ~Copyable>(
            _ body: (consuming ScratchFrame<LayoutPass.Entry>) -> R
        ) -> R {
            layoutEntries.withFrame(body)
        }

        func withDiffEngine<R: ~Copyable>(_ body: (inout KeyedDiffEngine) -> R) -> R {
            body(&diffEngine)
        }
    }

    private struct MountBuffers: ~Copyable {
        var layoutNodes = ScratchBuffer<LayoutNode>(minimumCapacity: 16)
        var registrations = ScratchBuffer<SlotRegistration>(minimumCapacity: 16)

        mutating func withFrames<R: ~Copyable>(
            _ body: (consuming ScratchFrame<LayoutNode>, consuming ScratchFrame<SlotRegistration>) -> R
        ) -> R {
            body(layoutNodes.frame(), registrations.frame())
        }
    }
}

extension Scheduler.ScratchStorage {
    /// Runs `load` and returns where the environment slots it loaded start.
    func recordingEnvironmentLoads(_ load: () -> Void) -> Int {
        let start = environmentLoads.count
        let enclosing = EnvironmentLoads.recorder.value
        EnvironmentLoads.recorder.value = Unmanaged.passUnretained(self).toOpaque()
        load()
        EnvironmentLoads.recorder.value = enclosing
        return start
    }

    /// Removes the environment slots recorded from `start` on, handing each to `body`.
    func takeEnvironmentLoads(from start: Int, _ body: (EnvironmentSlot) -> Void) {
        while environmentLoads.count > start {
            body(environmentLoads.removeLast())
        }
    }
}
