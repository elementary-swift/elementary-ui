import BasicContainers
import SpanPreview

/// Something mounted that has work to do when its slot is dropped: release
/// a listener, break a reference cycle, stop an animation. Everything else in
/// a dropped slot is simply released.
///
/// In Embedded Swift, a generic conformer's witness table is specialized as
/// serialized, which duplicates everything its `unmount` reaches. Generic types
/// with heavy `unmount` work conform through a non-generic base (code size).
protocol Unmountable: AnyObject {
    func unmount(_ context: inout _CommitContext)
}

/// Something registered with the slot that owns it while the slot mounts.
enum SlotRegistration: ~Copyable {
    /// Runs when the slot is dropped.
    case unmountable(any Unmountable)
    /// A transition element at the slot's top level: it plays when the slot
    /// leaves, and is marked unmounted when the slot is dropped.
    case transition(_TransitionElement)
    /// A dependency of a node in the slot, removed when the slot is dropped.
    case dependency(Dependency)
    /// A scheduled node in the slot, which owns what its body registered: paused
    /// with it while the slot is dropped, and unmounted with it.
    case function(SchedulableNode)
    /// A container in the slot: its slots pause, resume and unmount with this one.
    case container(MountContainer)
}

/// The registrations of a slot or a scheduled node, in order: none or a single
/// one without allocating, more in one exactly sized allocation.
///
/// Nodes register after mounting their children, so running the registrations
/// in order unmounts children before their parents and siblings in order.
enum SlotRegistrations: ~Copyable {
    case none
    case one(SlotRegistration)
    case many(RigidArray<SlotRegistration>)

    mutating func take() -> SlotRegistrations {
        let taken = consume self
        self = .none
        return taken
    }

    // inline(__always): the walk is on every slot drop, and the closure call costs more than the work
    @inline(__always)
    borrowing func forEach(_ body: (borrowing SlotRegistration) -> Void) {
        switch self {
        case .none:
            break
        case .one(let registration):
            body(registration)
        case .many(let registrations):
            let registrations = registrations.span
            for index in registrations.indices {
                body(registrations[unchecked: index])
            }
        }
    }

    borrowing func collectTransitions(into result: inout [_TransitionElement]) {
        forEach { registration in
            switch registration {
            case .transition(let element): result.append(element)
            // a function at the slot's top level holds the transitions of its body
            case .function(let node): node.registrations.collectTransitions(into: &result)
            default: break
            }
        }
    }

    /// Pauses the scheduled nodes of a dropped slot, including those in nested containers.
    borrowing func pauseScheduling() {
        forEach { registration in
            switch registration {
            case .function(let node): node.pauseScheduling()
            case .container(let container): container.pauseScheduling()
            default: break
            }
        }
    }

    /// Resumes what ``pauseScheduling()`` paused, queueing nodes that missed an update.
    borrowing func resumeScheduling(_ tx: inout _TransactionContext) {
        forEach { registration in
            switch registration {
            case .function(let node): node.resumeScheduling(&tx)
            case .container(let container): container.resumeScheduling(&tx)
            default: break
            }
        }
    }

    consuming func unmount(_ context: inout _CommitContext) {
        switch consume self {
        case .none:
            break
        case .one(let registration):
            registration.unmount(&context)
        case .many(var registrations):
            registrations.consumeAll { span in
                while let registration = span.popFirst() {
                    registration.unmount(&context)
                }
            }
        }
    }
}

private extension SlotRegistration {
    consuming func unmount(_ context: inout _CommitContext) {
        switch consume self {
        case .unmountable(let entry):
            entry.unmount(&context)
        case .transition(let element):
            element.isUnmounted = true
        case .dependency(let dependency):
            dependency.remove()
        case .function(let node):
            node.unmount(&context)
        case .container(let container):
            container.unmount(&context)
        }
    }
}
