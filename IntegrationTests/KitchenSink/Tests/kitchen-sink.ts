import { test as base, expect, type Locator, type Page } from "@playwright/test";

/** Fails any test that logs a console error or warning, or throws (including wasm traps). */
export const test = base.extend({
  page: async ({ page }, use) => {
    const problems: string[] = [];
    page.on("pageerror", (error) => problems.push(String(error)));
    page.on("console", (message) => {
      if (message.type() === "error" || message.type() === "warning") problems.push(message.text());
    });
    await use(page);
    expect(problems, "console errors and warnings").toEqual([]);
  },
});

export { expect };

export async function open(page: Page, path: string, caseId?: string) {
  await page.goto(caseId ? `${path}?case=${caseId}` : path);
  await page.waitForFunction(() => (globalThis as any).__kitchenSinkReady === true);
  await expect(page.locator("[data-case]").first()).toBeVisible();
}

export function tile(page: Page, id: string) {
  return page.locator(`[data-case="${id}"]`);
}

export function control(page: Page, id: string) {
  return page.locator(`[data-control="${id}"]`);
}

/** Waits until nothing in `target` animates; animations start a frame after the state change. */
export async function settle(target: Locator) {
  await target.evaluate(async (element) => {
    const frame = () => new Promise(requestAnimationFrame);
    await frame();
    await frame();
    while (element.getAnimations({ subtree: true }).length > 0) await frame();
  });
}

/**
 * Clicks `clickSelector` (inside `target`) and records `measure(target)` on every frame for `ms`.
 * `measure` is sent to the page as source, so it cannot capture variables.
 */
export async function sampleFrames<T>(
  target: Locator,
  clickSelector: string | null,
  ms: number,
  measure: (element: HTMLElement) => T
): Promise<T[]> {
  return target.evaluate(
    async (element, [clickSelector, ms, source]) => {
      const measure = new Function(`return (${source})`)();
      if (clickSelector) (element.querySelector(clickSelector) as HTMLElement).click();
      const samples = [];
      const start = performance.now();
      while (performance.now() - start < ms) {
        samples.push(measure(element));
        await new Promise(requestAnimationFrame);
      }
      samples.push(measure(element));
      return samples;
    },
    [clickSelector, ms, measure.toString()] as const
  );
}

/** Offset of the dot in `element` (a `.track` or its container), to 0.1px. Runs in the page; pass it to `sampleFrames`. */
export function trackX(element: Element) {
  const track = element.matches(".track") ? element : element.querySelector(".track")!;
  return Math.round((track.querySelector(".dot")!.getBoundingClientRect().left - track.getBoundingClientRect().left) * 10) / 10;
}

export function dotX(track: Locator) {
  return track.evaluate(trackX);
}
