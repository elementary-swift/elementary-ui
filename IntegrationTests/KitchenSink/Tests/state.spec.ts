import { expect, open, test, tile } from "./kitchen-sink";

test("$binding writes through to the parent and back", async ({ page }) => {
  await open(page, "/state", "binding-child");
  const demo = tile(page, "binding-child");
  await demo.locator(".increment").click();
  await demo.locator(".increment").click();
  await expect(demo.locator("output.parent")).toHaveText("2");
  await expect(demo.locator("output.child")).toHaveText("2");
  await demo.locator(".reset").click();
  await expect(demo.locator("output.child")).toHaveText("0");
});

test("@Reactive object updates every reader", async ({ page }) => {
  await open(page, "/state", "reactive-object");
  const demo = tile(page, "reactive-object");
  await demo.locator("input").fill("Ada");
  await expect(demo.locator("output.mirror")).toHaveText(["Ada", "Ada"]);
});

test("@ReactiveIgnored changes render only with the next tracked change", async ({ page }) => {
  await open(page, "/state", "reactive-ignored");
  const demo = tile(page, "reactive-ignored");
  await demo.locator(".bump-ignored").click();
  await demo.locator(".bump-ignored").click();
  await expect(demo.locator("output.ignored")).toHaveText("0");
  await demo.locator(".bump-tracked").click();
  await expect(demo.locator("output.tracked")).toHaveText("x");
  await expect(demo.locator("output.ignored")).toHaveText("2");
});

test("environment values propagate and can be overridden", async ({ page }) => {
  await open(page, "/state", "environment-value");
  const demo = tile(page, "environment-value");
  await expect(demo.locator(".outer > output")).toHaveText("outer");
  await expect(demo.locator(".inner > output")).toHaveText("inner override");
  await demo.locator("input").fill("changed");
  await expect(demo.locator(".outer > output")).toHaveText("changed");
  await expect(demo.locator(".inner > output")).toHaveText("inner override");
});

test("environment value falls back to its default", async ({ page }) => {
  await open(page, "/state", "environment-default");
  await expect(tile(page, "environment-default").locator("output")).toHaveText("default");
});

test("environment objects reach required and optional readers", async ({ page }) => {
  await open(page, "/state", "environment-object");
  const demo = tile(page, "environment-object");
  await demo.locator("input").fill("Ada");
  await expect(demo.locator("output.object")).toHaveText("Ada");
  await expect(demo.locator("output.optional")).toHaveText("Ada");
});

test("optional environment object is nil without a provider", async ({ page }) => {
  await open(page, "/state", "environment-object-missing");
  await expect(tile(page, "environment-object-missing").locator("output.optional")).toHaveText("nil");
});

test("onChange reports old and new values and ignores equal writes", async ({ page }) => {
  await open(page, "/state", "on-change");
  const demo = tile(page, "on-change");
  await demo.locator(".increment").click();
  await demo.locator(".increment").click();
  await demo.locator(".same").click();
  await expect(demo.locator(".log")).toHaveText("0 -> 1\n1 -> 2");
});

test("onChange(initial: true) also fires on appear", async ({ page }) => {
  await open(page, "/state", "on-change-initial");
  const demo = tile(page, "on-change-initial");
  await expect(demo.locator(".log")).toHaveText("count 0");
  await demo.getByRole("button").click();
  await expect(demo.locator(".log")).toHaveText("count 0\ncount 1");
});
