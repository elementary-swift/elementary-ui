import type { Page } from "@playwright/test";
import { expect, open, sampleFrames, settle, test, tile } from "./kitchen-sink";

test("siblings slide to make room for an inserted element", async ({ page }) => {
  await open(page, "/layout", "insert-middle");
  const demo = tile(page, "insert-middle");
  const before = (await demo.locator(".end").boundingBox())!.x;

  const xs = await sampleFrames(demo, "button", 1200, (element) => element.querySelector(".end")!.getBoundingClientRect().left);
  const after = xs.at(-1)!;
  expect(after).toBeGreaterThan(before);
  expect(xs.some((x) => x > before + 1 && x < after - 1), "moves through intermediate positions").toBe(true);
  await expect(demo.locator(".row span")).toHaveText(["start", "middle", "end"]);
});

test("animated keyed list keeps item state", async ({ page }) => {
  await open(page, "/layout", "keyed-list");
  const demo = tile(page, "keyed-list");
  const order = demo.locator("[data-item] b");

  await demo.locator('[data-item="1"] .increment').click();
  await demo.getByRole("button", { name: "Add" }).click();
  await demo.getByRole("button", { name: "Reverse" }).click();
  await settle(demo);
  await expect(order).toHaveText(["#3", "#2", "#1", "#4"]);
  await expect(demo.locator('[data-item="1"] output')).toHaveText("1");

  await demo.locator('[data-item="2"] .remove').click();
  await expect(demo.locator('[data-item="2"]')).toHaveCount(1);
  await settle(demo);
  await expect(order).toHaveText(["#3", "#1", "#4"]);
});

test("animateContainerSize animates only the opted-in container, growing from its top edge", async ({ page }) => {
  await open(page, "/layout", "container-size");
  const demo = tile(page, "container-size");
  const frames = await sampleFrames(demo, "button", 1200, (element) => {
    const [animated, fixed] = [".animated", ".static"].map((selector) => element.querySelector(selector)!.getBoundingClientRect());
    return { animated: Math.round(animated.height), fixed: Math.round(fixed.height), top: animated.top };
  });
  const heights = (key: "animated" | "fixed") => new Set(frames.map((frame) => frame[key]));
  expect(heights("animated").size, `animated: ${[...heights("animated")]}`).toBeGreaterThan(2);
  expect(heights("fixed").size, `static: ${[...heights("fixed")]}`).toBeLessThanOrEqual(2);
  expect(frames.at(-1)!.animated).toBe(frames.at(-1)!.fixed);
  for (const frame of frames) expect(frame.top).toBeCloseTo(frames[0].top, 1);
});

test("ForEach rows with transitions", async ({ page }) => {
  await open(page, "/layout", "range-transitions");
  const demo = tile(page, "range-transitions");
  await demo.getByRole("button", { name: "Add" }).click();
  await demo.getByRole("button", { name: "Add" }).click();
  await expect(demo.locator(".item")).toHaveText(["row 0", "row 1", "row 2"]);
  await demo.getByRole("button", { name: "Remove" }).click();
  await settle(demo);
  await expect(demo.locator(".item")).toHaveText(["row 0", "row 1"]);
});

test("a leaving item stays in place while it transitions out", async ({ page }) => {
  await open(page, "/layout", "keyed-list");
  const demo = tile(page, "keyed-list");
  const position = (element: HTMLElement) => {
    const item = element.querySelector('[data-item="2"]');
    if (!item) return null;
    const rect = item.getBoundingClientRect();
    const frame = element.getBoundingClientRect();
    return [Math.round((rect.left - frame.left) * 10) / 10, Math.round((rect.top - frame.top) * 10) / 10, Math.round(rect.width)];
  };
  const before = await demo.evaluate(position);
  const samples = (await sampleFrames(demo, '[data-item="2"] .remove', 300, position)).filter((sample) => sample !== null);
  expect(samples.length).toBeGreaterThan(5);
  for (const sample of samples) expect(sample).toEqual(before);
});

async function sampleBars(page: Page) {
  await open(page, "/layout", "container-size");
  const demo = tile(page, "container-size");
  await demo.getByRole("button", { name: "Add" }).click();
  await settle(demo);
  const frames = [];
  for (const button of ["button:nth-child(1)", "button:nth-child(2)"]) {
    frames.push(
      ...(await sampleFrames(demo, `.row ${button}`, 1100, (element) =>
        [...element.querySelectorAll(".animated .bar")].map((bar) => {
          const rect = bar.getBoundingClientRect();
          return { height: Math.round(rect.height * 10) / 10, left: rect.left };
        })
      ))
    );
  }
  return frames;
}

test("bars keep their height while the container resizes", async ({ page }) => {
  for (const frame of await sampleBars(page)) {
    for (const bar of frame) expect(bar.height).toBe(16);
  }
});

test("leaving bars stay in their column", async ({ page }) => {
  for (const frame of await sampleBars(page)) {
    for (const bar of frame) expect(bar.left).toBeCloseTo(frame[0].left, 1);
  }
});

/** Position of `[data-item="<id>"]` relative to the tile, to 0.1px; null once it is gone. */
function leavingItemPosition(id: string) {
  return new Function(
    "element",
    `const item = element.querySelector('[data-item="${id}"]');
    if (!item) return null;
    const rect = item.getBoundingClientRect();
    const frame = element.getBoundingClientRect();
    return [Math.round((rect.left - frame.left) * 10) / 10, Math.round((rect.top - frame.top) * 10) / 10, Math.round(rect.width)];`
  ) as (element: HTMLElement) => number[] | null;
}

test("a leaving item stays in place with no positioned ancestor", async ({ page }) => {
  await open(page, "/layout", "keyed-list-static");
  const demo = tile(page, "keyed-list-static");
  const position = leavingItemPosition("2");
  const before = await demo.evaluate(position);
  const samples = (await sampleFrames(demo, '[data-item="2"] .remove', 700, position)).filter((sample) => sample !== null);
  expect(samples.length).toBeGreaterThan(5);
  expect(samples.at(-1), "late in the leave").toEqual(before);
  for (const sample of samples) expect(sample).toEqual(before);
});

test("a leaving item stays in place in a static body that contains it", async ({ page }) => {
  await open(page, "/layout", "keyed-list-transformed");
  const demo = tile(page, "keyed-list-transformed");
  const position = leavingItemPosition("2");
  const before = await demo.evaluate(position);
  const samples = (await sampleFrames(demo, '[data-item="2"] .remove', 700, position)).filter((sample) => sample !== null);
  expect(samples.length).toBeGreaterThan(5);
  expect(samples.at(-1), "late in the leave").toEqual(before);
  for (const sample of samples) expect(sample).toEqual(before);
});

test("a leaving item stays in place in a scrolled container", async ({ page }) => {
  await open(page, "/layout", "keyed-list-scrolled");
  const demo = tile(page, "keyed-list-scrolled");
  await demo.locator(".scroll-list").evaluate((list) => (list.scrollTop = 60));
  const position = leavingItemPosition("5");
  const before = await demo.evaluate(position);
  const samples = (await sampleFrames(demo, '[data-item="5"] .remove', 700, position)).filter((sample) => sample !== null);
  expect(samples.length).toBeGreaterThan(5);
  expect(samples.at(-1), "late in the leave").toEqual(before);
  for (const sample of samples) expect(sample).toEqual(before);
});
