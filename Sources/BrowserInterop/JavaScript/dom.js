// Multi-step DOM operations done in one call, saving a Wasm/JS round trip per step.

export function domRect(element) {
  const rect = element.getBoundingClientRect();
  return { x: rect.x, y: rect.y, width: rect.width, height: rect.height };
}

export function domScrollOffset() {
  return { x: window.scrollX, y: window.scrollY };
}

// The border box relative to the offset parent's padding box (where `left`/`top` start),
// or null if the element is already out of flow.
export function domAbsolutePositionRect(element) {
  const position = getComputedStyle(element).position;
  if (position === "absolute" || position === "fixed") return null;
  const rect = element.getBoundingClientRect();
  const parent = element.offsetParent;
  if (!parent) return { x: rect.x, y: rect.y, width: rect.width, height: rect.height };
  const parentRect = parent.getBoundingClientRect();
  return {
    x: rect.x - parentRect.x - parent.clientLeft,
    y: rect.y - parentRect.y - parent.clientTop,
    width: rect.width,
    height: rect.height,
  };
}

const pinnedProperties = ["position", "left", "top", "width", "height", "margin-left", "margin-top", "box-sizing"];
const pinnedOriginals = new WeakMap();

export function domPinAbsolutePosition(element, x, y, width, height) {
  const style = element.style;
  if (!pinnedOriginals.has(element)) {
    pinnedOriginals.set(element, pinnedProperties.map((name) => style.getPropertyValue(name)));
  }
  style.position = "absolute";
  style.left = `${x}px`;
  style.top = `${y}px`;
  style.width = `${width}px`;
  style.height = `${height}px`;
  // the rect is the border box, so nothing may offset or resize it
  style.marginLeft = "0";
  style.marginTop = "0";
  style.boxSizing = "border-box";
}

export function domUnpinAbsolutePosition(element) {
  const originals = pinnedOriginals.get(element);
  if (!originals) return;
  pinnedOriginals.delete(element);
  pinnedProperties.forEach((name, index) => element.style.setProperty(name, originals[index]));
}

export function domAnimate(element, property, values, duration, composite, onFinish) {
  const animation = element.animate({ [property]: values }, { duration, fill: "forwards", composite });
  animation.persist();
  if (duration === 0) animation.pause();
  animation.onfinish = () => onFinish();
  return animation;
}

export function domRetargetAnimation(animation, property, values, duration) {
  animation.effect.setKeyframes({ [property]: values });
  animation.effect.updateTiming({ duration });
  animation.currentTime = 0;
  if (duration > 0) animation.play();
}
