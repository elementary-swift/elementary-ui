import type { Page } from "@playwright/test";
import { control, expect, open, settle, test, tile } from "./kitchen-sink";

type Geometry = { left: number; top: number; right: number; bottom: number; width: number; height: number; centerX: number; centerY: number };

// The subject is a 30×30 square at (25, 25) in an 80×80 frame.
const diagonal = 30 * Math.SQRT2;
const geometry: Record<string, Partial<Geometry>> = {
  offset: { left: 40, top: 25, width: 30, height: 30 },
  "rotate-center": { centerX: 40, centerY: 40, width: diagonal, height: diagonal },
  "rotate-top-leading": { top: 25, centerX: 25, width: diagonal, height: diagonal },
  "scale-center": { centerX: 40, centerY: 40, width: 48, height: 48 },
  "scale-bottom-trailing": { right: 55, bottom: 55, width: 48, height: 48 },
  "scale-x": { centerX: 40, centerY: 40, width: 48, height: 30 },
  "rotate-scale": { centerX: 40, centerY: 40, width: diagonal * 1.6, height: diagonal * 1.6 },
};
const styles: Record<string, [property: string, value: RegExp]> = {
  opacity: ["opacity", /^0\.25$/],
  blur: ["filter", /blur\(4px\)/],
  saturation: ["filter", /saturate\(0\)/],
  brightness: ["filter", /brightness\(1\.5\)/],
};

async function measure(page: Page, id: string): Promise<Geometry> {
  return tile(page, id).evaluate((element) => {
    const frame = element.querySelector(".effect-frame")!.getBoundingClientRect();
    const box = element.querySelector(".subject")!.getBoundingClientRect();
    const left = box.left - frame.left;
    const top = box.top - frame.top;
    return {
      left, top,
      right: left + box.width, bottom: top + box.height,
      width: box.width, height: box.height,
      centerX: left + box.width / 2, centerY: top + box.height / 2,
    };
  });
}

function expectGeometry(id: string, actual: Geometry, expected: Partial<Geometry>) {
  for (const [key, value] of Object.entries(expected)) {
    const got = actual[key as keyof Geometry];
    expect(Math.abs(got - value!), `${id} ${key}: ${got}`).toBeLessThan(0.75);
  }
}

const rest = { left: 25, top: 25, width: 30, height: 30 };

for (const kind of ["html", "svg"]) {
  for (const animated of [false, true]) {
    test(`${kind} effects (${animated ? "animated" : "immediate"})`, async ({ page }) => {
      const expected = kind === "svg" ? { ...geometry, "rotate-group": geometry["rotate-center"] } : geometry;
      const toggle = async () => {
        await control(page, animated ? "toggle" : "toggle-none").click();
        await settle(page.locator("main"));
      };
      const expectRest = async () => {
        for (const id of Object.keys(expected)) expectGeometry(id, await measure(page, `${kind}-${id}`), rest);
        for (const [id, [property, value]] of Object.entries(styles)) {
          await expect(tile(page, `${kind}-${id}`).locator(".subject"), id).not.toHaveCSS(property, value);
        }
      };

      await open(page, "/effects");
      await expectRest();
      await toggle();
      for (const [id, geometry] of Object.entries(expected)) expectGeometry(id, await measure(page, `${kind}-${id}`), geometry);
      for (const [id, [property, value]] of Object.entries(styles)) {
        await expect(tile(page, `${kind}-${id}`).locator(".subject"), id).toHaveCSS(property, value);
      }
      await toggle();
      await expectRest();
    });
  }
}
