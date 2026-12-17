import type { Page } from "@playwright/test";
import { control, expect, open, sampleFrames, settle, test, tile } from "./kitchen-sink";

const cases = [
  "identity", "opacity", "scale", "scale-top-leading", "offset-y", "move-top", "move-trailing",
  "slide", "push-bottom", "blur-replace", "blur-replace-up-up", "opacity-scale", "asymmetric",
  "asymmetric-push", "opacity-linear-2s", "custom", "transition-animation",
];

async function expectAtRest(page: Page) {
  for (const id of cases) {
    const box = tile(page, id).locator(".box");
    await expect(box, id).toHaveCount(1);
    await expect(box, id).toHaveCSS("opacity", "1");
    const [frame, rest] = await Promise.all([box.locator("..").boundingBox(), box.boundingBox()]);
    expect(rest, id).toEqual({ x: frame!.x + 1, y: frame!.y + 1, width: frame!.width - 2, height: frame!.height - 2 });
  }
}

test("every transition removes and reinserts its view", async ({ page }) => {
  await open(page, "/transitions");
  const main = page.locator("main");
  await expect(page.locator("[data-case]")).toHaveCount(cases.length);

  await control(page, "toggle-smooth").click();
  await settle(main);
  for (const id of cases) await expect(tile(page, id).locator(".box"), id).toHaveCount(0);

  await control(page, "toggle-smooth").click();
  await settle(main);
  await expectAtRest(page);
});

test("stacked opacity layers multiply", async ({ page }) => {
  await open(page, "/transitions", "asymmetric-push");
  const opacities = await sampleFrames(page.locator("body"), '[data-control="toggle-linear"]', 600, (element) =>
    Number(getComputedStyle(element.querySelector(".box")!).opacity)
  );
  expect(opacities.some((opacity) => opacity > 0 && opacity < 1), `${opacities}`).toBe(true);
});

test("removal waits for the transition's own animation", async ({ page }) => {
  await open(page, "/transitions");
  await control(page, "toggle-smooth").click();

  await expect(tile(page, "identity").locator(".box")).toHaveCount(0);
  for (const id of ["opacity-linear-2s", "transition-animation"]) {
    await expect(tile(page, id).locator(".box"), id).toHaveCount(1);
  }
  await settle(page.locator("main"));
  for (const id of ["opacity-linear-2s", "transition-animation"]) {
    await expect(tile(page, id).locator(".box"), id).toHaveCount(0);
  }
});

test("reinserting during a removal returns every view to rest", async ({ page }) => {
  await open(page, "/transitions");
  await control(page, "toggle-linear").click();
  await page.waitForTimeout(300);
  await control(page, "toggle-linear").click();
  await settle(page.locator("main"));
  await expectAtRest(page);
});

test("without animation views are removed immediately", async ({ page }) => {
  await open(page, "/transitions");
  await control(page, "toggle-none").click();
  await expect(page.locator(".box")).toHaveCount(0);
  expect(await page.evaluate(() => document.getAnimations().length)).toBe(0);
});
