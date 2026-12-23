// TODO: fix this type

extension DOM {

    @_spi(Benchmarking)
    public struct FocusAccessor: ~Copyable {
        let _focus: () -> Void
        let _blur: () -> Void

        var focusSink: EventSink?
        var blurSink: EventSink?

        public init(
            focus: @escaping () -> Void,
            blur: @escaping () -> Void,
            focusSink: consuming EventSink?,
            blurSink: consuming EventSink?
        ) {
            self._focus = focus
            self._blur = blur
            self.focusSink = focusSink
            self.blurSink = blurSink
        }

        func focus() {
            _focus()
        }

        func blur() {
            _blur()
        }

        /// Removing a focused element fires `blur` after the sinks are released, so stop listening first.
        consuming func unmount(_ node: Node, dom: DOMInteractor) {
            if let focusSink = focusSink.take() {
                dom.removeEventListener(node, event: "focus", sink: focusSink)
            }
            if let blurSink = blurSink.take() {
                dom.removeEventListener(node, event: "blur", sink: blurSink)
            }
        }

        deinit {
            // nothing to do I think
        }
    }

    @_spi(Benchmarking)
    public enum FocusEvent {
        case focus
        case blur
    }
}
