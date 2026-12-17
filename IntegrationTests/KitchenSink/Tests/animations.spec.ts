import { control, dotX, expect, open, sampleFrames, settle, test, tile, trackX } from "./kitchen-sink";

const curves = [
  "linear", "ease-in", "ease-out", "ease-in-out", "bezier", "smooth", "snappy", "bouncy", "custom-steps", "delay", "speed",
];

test("every curve arrives at the target and back", async ({ page }) => {
  await open(page, "/animations");
  const settleCurves = () => Promise.all(curves.map((id) => settle(tile(page, `curve-${id}`))));
  await control(page, "toggle").click();
  await settleCurves();
  for (const id of curves) expect(await dotX(tile(page, `curve-${id}`)), id).toBeCloseTo(120, 0);

  await control(page, "toggle").click();
  await settleCurves();
  for (const id of curves) expect(await dotX(tile(page, `curve-${id}`)), id).toBeCloseTo(0, 0);
});

test("curves move while animating", async ({ page }) => {
  await open(page, "/animations");
  await control(page, "toggle").click();
  await page.waitForTimeout(400);
  const [linear, easeIn, easeOut, delay] = await Promise.all(
    ["linear", "ease-in", "ease-out", "delay"].map((id) => dotX(tile(page, `curve-${id}`)))
  );
  expect(easeIn).toBeGreaterThan(0);
  expect(easeIn).toBeLessThan(linear);
  expect(easeOut).toBeGreaterThan(linear);
  expect(easeOut).toBeLessThan(120);
  expect(delay, "delay(1) has not started").toBe(0);
});

test("speed(4) finishes a 2s animation before a 1s one", async ({ page }) => {
  await open(page, "/animations");
  await control(page, "toggle").click();
  await expect.poll(() => dotX(tile(page, "curve-speed"))).toBeCloseTo(120, 0);
  expect(await dotX(tile(page, "curve-linear"))).toBeLessThan(119);
});

// CSS-animated values are sampled at 40 Hz and interpolated in between, so steps get a short ramp.
test("CustomAnimation holds each of its steps", async ({ page }) => {
  await open(page, "/animations", "curve-custom-steps");
  const samples = await sampleFrames(page.locator("main"), '[data-control="toggle"]', 1300, trackX);
  for (const step of [30, 60, 90]) {
    expect(samples.filter((x) => x === step).length, `${step} in ${samples}`).toBeGreaterThan(5);
  }
  expect(samples.at(-1)).toBe(120);
});

test("withAnimation completion runs after the animation", async ({ page }) => {
  await open(page, "/animations", "completion");
  const demo = tile(page, "completion");
  await demo.locator(".run").click();
  await expect(demo.locator(".log")).toHaveText("start");
  await settle(demo);
  await expect(demo.locator(".log")).toHaveText("start\ndone");
});

test("Transaction.disablesAnimation skips .animation(_:value:)", async ({ page }) => {
  await open(page, "/animations", "disables-animation");
  const demo = tile(page, "disables-animation");

  const jumped = await sampleFrames(demo, ".disabled", 100, trackX);
  expect(jumped.slice(2).every((x) => x === 120), `${jumped}`).toBe(true);

  const animated = await sampleFrames(demo, ".animated", 300, trackX);
  expect(animated.some((x) => x > 0 && x < 120), `${animated}`).toBe(true);
});

test(".transaction { $0.animation = nil } opts a subtree out", async ({ page }) => {
  await open(page, "/animations", "transaction-modifier");
  const demo = tile(page, "transaction-modifier");
  await demo.locator(".run").click();
  await expect.poll(() => dotX(demo.locator(".instant"))).toBe(120);
  expect(await dotX(demo.locator(".animated"))).toBeLessThan(120);
});

test("interrupting a spring retargets without reaching the old target", async ({ page }) => {
  await open(page, "/animations", "retarget");
  const demo = tile(page, "retarget");
  await demo.locator(".right").click();
  await page.waitForTimeout(150);
  const samples = await sampleFrames(demo, ".left", 1500, trackX);
  expect(Math.max(...samples)).toBeLessThan(120);
  expect(samples.at(-1)).toBeCloseTo(0, 0);
});

test("custom Animatable interpolates its own value", async ({ page }) => {
  await open(page, "/animations", "animatable");
  const demo = tile(page, "animatable");
  // interpolating the angle keeps the dot on the circle; interpolating the transform would cut the corner
  const radii = await sampleFrames(demo, ".run", 700, (element) => {
    const orbit = element.querySelector(".orbit")!.getBoundingClientRect();
    const dot = element.querySelector(".dot")!.getBoundingClientRect();
    return Math.hypot(dot.left + 10 - (orbit.left + 40), dot.top + 10 - (orbit.top + 40));
  });
  for (const radius of radii) expect(radius).toBeCloseTo(30, 0);
});

test("looping PhaseAnimator keeps running", async ({ page }) => {
  await open(page, "/animations", "phase-loop");
  await expect.poll(() => tile(page, "phase-loop").evaluate((e) => e.getAnimations({ subtree: true }).length)).toBeGreaterThan(0);
});

test("triggered phaseAnimator returns to its first phase", async ({ page }) => {
  await open(page, "/animations", "phase-trigger");
  const dot = tile(page, "phase-trigger").locator(".dot");
  const rest = await dot.boundingBox();
  await tile(page, "phase-trigger").getByRole("button", { name: "Trigger" }).click();
  await expect.poll(async () => (await dot.boundingBox())!.y).not.toBe(rest!.y);
  await settle(tile(page, "phase-trigger"));
  expect(await dot.boundingBox()).toEqual(rest);
});
