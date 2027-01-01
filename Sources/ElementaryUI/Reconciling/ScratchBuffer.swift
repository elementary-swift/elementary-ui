import BasicContainers
import ContainersPreview
import SpanPreview

/// A reused buffer for collecting elements: once it has grown, collecting does not allocate.
///
/// Users that nest share one buffer. Each remembers the `count` it started at, and
/// takes what was appended since.
struct ScratchBuffer<Element: ~Copyable>: ~Copyable {
    private var storage: UniqueArray<Element>

    init(minimumCapacity: Int) {
        storage = UniqueArray(minimumCapacity: minimumCapacity)
    }

    var count: Int { storage.count }
    var isEmpty: Bool { storage.isEmpty }

    @inline(__always)
    mutating func append(_ element: consuming Element) {
        storage.append(element)
    }

    mutating func removeLast() -> Element {
        storage.removeLast()
    }

    /// Moves out the elements from `start` on, into exactly sized storage that is not
    /// allocated when there are none.
    mutating func take(from start: Int) -> RigidArray<Element> {
        let count = storage.count - start
        var result = RigidArray<Element>(capacity: count)
        storage.consumeLast(count) { span in
            result.append(moving: &span)
        }
        return result
    }

    /// Hands the elements from `start` on to `body` and removes them; what `body` does
    /// not consume is dropped.
    mutating func drain(from start: Int, _ body: (inout InputSpan<Element>) -> Void) {
        storage.consumeLast(storage.count - start, consumingWith: body)
    }
}
