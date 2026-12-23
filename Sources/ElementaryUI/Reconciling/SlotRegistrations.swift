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

/// An element that can take focus while its slot is active.
protocol FocusTarget: Unmountable {
    func setLeaveStatus(isLeaving: Bool)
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
    case function(SchedulableNode)
    case container(MountContainer)
    case focusTarget(any FocusTarget)
}

/// Nodes register after mounting their children, so running the registrations
/// in order unmounts children before their parents and siblings in order.
enum SlotRegistrations: ~Copyable {
    case none
    case one(SlotRegistration)
    case many(RigidArray<SlotRegistration>)

    // inline(__always): the closure call costs more than the walk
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
            default: break
            }
        }
    }

    borrowing func setLeaveStatus(isLeaving: Bool, tx: inout _TransactionContext) {
        forEach { registration in
            switch registration {
            case .function(let node): node.setLeaveStatus(isLeaving: isLeaving, tx: &tx)
            case .container(let container): container.setLeaveStatus(isLeaving: isLeaving, tx: &tx)
            case .focusTarget(let target): target.setLeaveStatus(isLeaving: isLeaving)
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
        case .focusTarget(let target):
            target.unmount(&context)
        }
    }
}

extension ScratchFrame where Element == SlotRegistration {
    /// Makes `dependent` depend on `source` until the slot these registrations end up in is dropped.
    mutating func addDependency(of dependent: DependencyNode, on source: DependencyNode) {
        append(.dependency(dependent.addDependency(on: source)))
    }
}
