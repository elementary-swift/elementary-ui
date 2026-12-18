// Positioning of leaving FLIP items, kept apart from dom.js so it can be pruned when FLIP is unused.

// The border box relative to where `left`/`top` start: the containing block's padding box at scroll origin,
// or null if the element is already out of flow.
export function flipAbsolutePositionRect(element) {
  const position = getComputedStyle(element).position;
  if (position === "absolute" || position === "fixed") return null;
  const rect = element.getBoundingClientRect();
  const parent = element.offsetParent;
  // a static <body> is only offsetParent's fallback: the containing block is then the page origin
  if (!parent || (parent === document.body && getComputedStyle(parent).position === "static")) {
    return { x: rect.x + scrollX, y: rect.y + scrollY, width: rect.width, height: rect.height };
  }
  const parentRect = parent.getBoundingClientRect();
  return {
    x: rect.x - parentRect.x - parent.clientLeft + parent.scrollLeft,
    y: rect.y - parentRect.y - parent.clientTop + parent.scrollTop,
    width: rect.width,
    height: rect.height,
  };
}

const pinnedProperties = ["position", "left", "top", "width", "height", "margin-left", "margin-top", "box-sizing"];
const pinnedOriginals = new WeakMap();

export function flipPinAbsolutePosition(element, x, y, width, height) {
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

export function flipUnpinAbsolutePosition(element) {
  const originals = pinnedOriginals.get(element);
  if (!originals) return;
  pinnedOriginals.delete(element);
  pinnedProperties.forEach((name, index) => element.style.setProperty(name, originals[index]));
}
