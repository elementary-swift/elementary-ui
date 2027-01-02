import BasicContainers
import ContainersPreview
import SpanPreview

extension UniqueArray where Element: ~Copyable {
    /// Moves the last `count` elements into exactly sized storage, which is not
    /// allocated when there are none.
    mutating func takeLast(_ count: Int) -> RigidArray<Element> {
        var result = RigidArray<Element>(capacity: count)
        consumeLast(count) { span in
            result.append(moving: &span)
        }
        return result
    }
}
