// Browser side of ElementaryRouter: history sync, link interception, scroll restoration.

const INDEX_KEY = "__elementaryRouterIndex";
const SCROLL_KEY = "__elementaryRouterScroll";

let bridge = null;
let currentIndex = 0;
let interceptsLinks = true;
let ignoredPops = 0;
// how the last history change happened: "push", "replace", or "traverse"
let lastKind = "replace";
const scrollPositions = new Map();

function currentURL() {
  return location.pathname + location.search + location.hash;
}

function saveScroll(index) {
  scrollPositions.set(index, [window.scrollX, window.scrollY]);
}

// Also stores the position in the current entry, so it survives reloads.
function persistScroll() {
  saveScroll(currentIndex);
  history.replaceState({ ...(history.state ?? {}), [SCROLL_KEY]: [window.scrollX, window.scrollY] }, "");
}

function onPopState(event) {
  let index = event.state?.[INDEX_KEY];
  if (typeof index !== "number") {
    // a new entry the router did not create (e.g. a native hash link): number it as the next one
    index = currentIndex + 1;
    const state = event.state !== null && typeof event.state === "object" ? event.state : {};
    history.replaceState({ ...state, [INDEX_KEY]: index }, "");
  }
  if (ignoredPops > 0) {
    ignoredPops -= 1;
    currentIndex = index;
    return;
  }
  saveScroll(currentIndex);
  lastKind = "traverse";
  bridge.traverse(currentURL(), index);
}

function onClick(event) {
  if (!interceptsLinks || event.defaultPrevented || event.button !== 0) return;
  if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;

  const anchor = event.target instanceof Element ? event.target.closest("a[href]") : null;
  if (!anchor) return;

  const target = anchor.getAttribute("target");
  if (target && target !== "_self") return;
  if (anchor.hasAttribute("download") || anchor.hasAttribute("data-router-ignore")) return;
  const rel = anchor.getAttribute("rel");
  if (rel && rel.split(/\s+/).includes("external")) return;

  const href = typeof anchor.href === "string" ? anchor.href : anchor.href?.baseVal;
  if (!href) return;
  const url = new URL(href, location.href);
  if (url.origin !== location.origin) return;

  if (bridge.navigate(url.pathname + url.search + url.hash)) event.preventDefault();
}

function decodeHash(hash) {
  try {
    return decodeURIComponent(hash);
  } catch {
    return hash;
  }
}

export function routerInstall(routerBridge) {
  bridge = routerBridge;
  if ("scrollRestoration" in history) history.scrollRestoration = "manual";

  const state = history.state;
  if (state && typeof state[INDEX_KEY] === "number") {
    currentIndex = state[INDEX_KEY];
  } else {
    history.replaceState({ ...(state ?? {}), [INDEX_KEY]: currentIndex }, "");
  }

  const saved = history.state?.[SCROLL_KEY];
  if (saved) requestAnimationFrame(() => window.scrollTo(saved[0], saved[1]));

  window.addEventListener("popstate", onPopState);
  document.addEventListener("click", onClick);
  window.addEventListener("pagehide", persistScroll);
  return currentURL();
}

export function routerBase() {
  const base = document.querySelector("base[href]");
  if (!base) return "/";
  const url = new URL(base.href);
  return url.origin === location.origin ? url.pathname : "/";
}

export function routerCurrentIndex() {
  return currentIndex;
}

export function routerSetInterceptsLinks(value) {
  interceptsLinks = value;
}

export function routerPush(url, index) {
  persistScroll();
  history.pushState({ [INDEX_KEY]: index }, "", url);
  currentIndex = index;
  lastKind = "push";
}

export function routerReplace(url, index) {
  history.replaceState({ ...(history.state ?? {}), [INDEX_KEY]: index }, "", url);
  currentIndex = index;
  lastKind = "replace";
}

export function routerGo(delta, silent) {
  if (silent) ignoredPops += 1;
  history.go(delta);
}

export function routerDidNavigate(index, pathChanged, hash) {
  const kind = lastKind;
  currentIndex = index;
  // after the render has been committed
  requestAnimationFrame(() => {
    if (kind === "traverse") {
      const position = scrollPositions.get(index) ?? history.state?.[SCROLL_KEY];
      if (position) {
        window.scrollTo(position[0], position[1]);
        return;
      }
    }
    if (hash) {
      const element = document.getElementById(decodeHash(hash));
      if (element) {
        element.scrollIntoView();
        return;
      }
    }
    if (pathChanged && kind !== "replace") window.scrollTo(0, 0);
  });
}
