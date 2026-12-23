import { expect, open, test, tile } from "./kitchen-sink";

test("enum FocusState drives and follows DOM focus", async ({ page }) => {
  await open(page, "/focus", "focus-enum");
  const demo = tile(page, "focus-enum");
  const focused = demo.locator("output.focused");

  await demo.locator(".focus-second").click();
  await expect(demo.locator("input.second")).toBeFocused();
  await expect(focused).toHaveText("second");

  await demo.locator("input.first").click();
  await expect(focused).toHaveText("first");

  await demo.locator(".clear").click();
  await expect(demo.locator("input.first")).not.toBeFocused();
  await expect(focused).toHaveText("nil");

  await demo.locator("input.second").fill("");
  await expect(demo.locator("input.first")).toBeFocused();
});

test("Bool FocusState", async ({ page }) => {
  await open(page, "/focus", "focus-bool");
  const demo = tile(page, "focus-bool");
  await demo.locator(".toggle").click();
  await expect(demo.locator("input")).toBeFocused();
  await expect(demo.locator("output.focused")).toHaveText("true");
  await demo.locator("input").blur();
  await expect(demo.locator("output.focused")).toHaveText("false");
});

test("a field can be focused in the update that inserts it", async ({ page }) => {
  await open(page, "/focus", "focus-inserted");
  const demo = tile(page, "focus-inserted");
  await demo.locator(".edit").click();
  await expect(demo.locator("input")).toBeFocused();
});

test("a field can be focused in the update that enables it", async ({ page }) => {
  await open(page, "/focus", "focus-enabled");
  const demo = tile(page, "focus-enabled");
  await demo.locator("input").pressSequentially("abc");
  await expect(demo.locator("input")).toBeDisabled();
  await demo.locator(".again").click();
  await expect(demo.locator("input")).toBeFocused();
});

test("focus moves to the replacement while the old field animates out", async ({ page }) => {
  await open(page, "/focus", "focus-swapped");
  const demo = tile(page, "focus-swapped");
  await demo.locator("input.first").click();

  await demo.locator(".swap").click();
  await expect(demo.locator("input.second")).toBeFocused();
  await expect(demo.locator("input.first")).toBeAttached();

  await demo.locator(".swap").click();
  await expect(demo.locator("input.first")).toBeFocused();
  await expect(demo.locator("input.second")).toBeAttached();
});

test("assigning the focused value doesn't move focus between duplicates", async ({ page }) => {
  await open(page, "/focus", "focus-enum");
  const demo = tile(page, "focus-enum");
  await demo.getByText("Show double-bind").click();
  for (const input of [demo.locator("input").last(), demo.locator("input.first")]) {
    await input.click();
    // unlike a real click, this leaves focus in the field
    await demo.locator(".focus-first").dispatchEvent("click");
    await expect(demo.locator("output.focused")).toHaveText("first");
    await expect(input).toBeFocused();
  }
});
