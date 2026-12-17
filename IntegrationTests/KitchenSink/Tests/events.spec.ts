import { expect, open, test, tile } from "./kitchen-sink";

test("onClick passes the MouseEvent", async ({ page }) => {
  await open(page, "/events", "click");
  const demo = tile(page, "click");
  await demo.locator(".click-target").click({ position: { x: 10, y: 20 } });
  await expect(demo.locator("output.clicks")).toHaveText("1");
  await expect(demo.locator("output.last")).toHaveText("10,20");
  await demo.locator(".click-target").click({ position: { x: 30, y: 5 }, modifiers: ["Shift"] });
  await expect(demo.locator("output.last")).toHaveText("30,5 shift");
});

test("bindValue(String) is two-way", async ({ page }) => {
  await open(page, "/events", "bind-text");
  const demo = tile(page, "bind-text");
  await demo.locator("input").fill("Swift");
  await expect(demo.locator("output")).toHaveText("Swift");
  await demo.getByRole("button").click();
  await expect(demo.locator("input")).toHaveValue("Set");
});

test("bindValue(Double?) parses and clears", async ({ page }) => {
  await open(page, "/events", "bind-number");
  const demo = tile(page, "bind-number");
  await demo.locator("input").fill("3.25");
  await expect(demo.locator("output")).toHaveText("3.25");
  await demo.locator("input").fill("");
  await expect(demo.locator("output")).toHaveText("nil");
  await demo.getByRole("button").click();
  await expect(demo.locator("input")).toHaveValue("42");
});

test("bindChecked is two-way", async ({ page }) => {
  await open(page, "/events", "bind-checked");
  const demo = tile(page, "bind-checked");
  await demo.locator("input").uncheck();
  await expect(demo.locator("output")).toHaveText("false");
  await demo.getByRole("button").click();
  await expect(demo.locator("input")).toBeChecked();
});

test("onInput reports data and target value", async ({ page }) => {
  await open(page, "/events", "on-input");
  const demo = tile(page, "on-input");
  await demo.locator("input").pressSequentially("ab");
  await expect(demo.locator(".log")).toHaveText("a -> a\nb -> ab");
});

test("onKeyDown reports keys", async ({ page }) => {
  await open(page, "/events", "key-down");
  const demo = tile(page, "key-down");
  await demo.locator("input").press("x");
  await demo.locator("input").press("Enter");
  await expect(demo.locator("output")).toHaveText("x Enter");
});

test("global key events are received only while mounted", async ({ page }) => {
  await open(page, "/events", "global-key-down");
  const demo = tile(page, "global-key-down");
  await page.keyboard.press("q");
  await expect(demo.locator("output")).toHaveText("q");
  await demo.locator(".toggle").click();
  await page.keyboard.press("w");
  await demo.locator(".toggle").click();
  await expect(demo.locator("output")).toHaveText("q");
  await page.keyboard.press("e");
  await expect(demo.locator("output")).toHaveText("e");
});

test("drag follows the mouse until released, inside or outside the track", async ({ page }) => {
  await open(page, "/events", "drag");
  const demo = tile(page, "drag");
  const drag = async (dx: number, releaseBelow: number) => {
    const handle = (await demo.locator(".drag-handle").boundingBox())!;
    const [x, y] = [handle.x + 10, handle.y + 10];
    await page.mouse.move(x, y);
    await page.mouse.down();
    await page.mouse.move(x + dx, y, { steps: 3 });
    await page.mouse.move(x + dx, y + releaseBelow, { steps: 3 });
    await page.mouse.up();
    // a released drag must not follow the mouse back over the track
    await page.mouse.move(x + dx + 40, y, { steps: 3 });
  };
  await drag(60, 0);
  await expect(demo.locator("output")).toHaveText("60");
  await drag(-30, 200);
  await expect(demo.locator("output")).toHaveText("30");
});

test("onAnimationFrame fires every frame while mounted", async ({ page }) => {
  await open(page, "/events", "animation-frame");
  const demo = tile(page, "animation-frame");
  const frames = async () => Number(await demo.locator("output").textContent());

  await demo.locator(".toggle").click();
  await expect.poll(frames).toBeGreaterThan(5);
  await demo.locator(".toggle").click();
  const stopped = await frames();
  await page.waitForTimeout(200);
  expect(await frames()).toBe(stopped);
});

test("SVG elements handle clicks", async ({ page }) => {
  await open(page, "/events", "svg-click");
  const demo = tile(page, "svg-click");
  await demo.locator("circle").click();
  await expect(demo.locator("output")).toHaveText("1");
  await expect(demo.locator("circle")).toHaveAttribute("fill", "#e3562a");
});
