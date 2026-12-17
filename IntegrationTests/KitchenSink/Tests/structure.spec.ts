import { expect, open, test, tile } from "./kitchen-sink";

test("if / else swaps element types", async ({ page }) => {
  await open(page, "/structure", "if-else");
  const demo = tile(page, "if-else");
  await expect(demo.locator(".output b")).toHaveText("bold");
  await demo.getByRole("button", { name: "Toggle" }).click();
  await expect(demo.locator(".output i")).toHaveText("italic");
  await expect(demo.locator(".output b")).toHaveCount(0);
});

test("switch renders the matching case", async ({ page }) => {
  await open(page, "/structure", "switch");
  const demo = tile(page, "switch");
  const output = demo.locator(".output");
  await expect(output.locator("span")).toHaveText("case a");
  await demo.getByRole("button", { name: "B" }).click();
  await expect(output.locator("b")).toHaveText("case b");
  await demo.getByRole("button", { name: "C" }).click();
  await expect(output.locator(".counter")).toHaveCount(1);
  await demo.getByRole("button", { name: "A" }).click();
  await expect(output.locator("> *")).toHaveText(["case a"]);
});

test("if let inserts between static siblings", async ({ page }) => {
  await open(page, "/structure", "optional");
  const demo = tile(page, "optional");
  await expect(demo.locator(".output")).toHaveText("before after");
  await demo.getByRole("button", { name: "Set" }).click();
  await expect(demo.locator(".output")).toHaveText("before Ada after");
  await demo.getByRole("button", { name: "Clear" }).click();
  await expect(demo.locator(".output b")).toHaveCount(0);
});

test("Group inserts its children in place", async ({ page }) => {
  await open(page, "/structure", "group");
  const demo = tile(page, "group");
  await demo.getByRole("button", { name: "Toggle" }).click();
  await expect(demo.locator(".output span")).toHaveText(["first", "a", "b", "last"]);
  await demo.getByRole("button", { name: "Toggle" }).click();
  await expect(demo.locator(".output span")).toHaveText(["first", "last"]);
});

test("keyed ForEach keeps per-item state through inserts, reorder and removal", async ({ page }) => {
  await open(page, "/structure", "foreach-keyed");
  const demo = tile(page, "foreach-keyed");
  const item = (id: number) => demo.locator(`[data-item="${id}"]`);
  const order = demo.locator("[data-item] b");

  await item(1).locator(".increment").click();
  await item(2).locator(".increment").click();
  await item(2).locator(".increment").click();

  await demo.getByRole("button", { name: "Prepend" }).click();
  await demo.getByRole("button", { name: "Append" }).click();
  await expect(order).toHaveText(["#3", "#1", "#2", "#4"]);

  await demo.getByRole("button", { name: "Reverse" }).click();
  await expect(order).toHaveText(["#4", "#2", "#1", "#3"]);

  await item(2).locator(".remove").click();
  await expect(order).toHaveText(["#4", "#1", "#3"]);
  await expect(item(1).locator("output")).toHaveText("1");
  await expect(item(3).locator("output")).toHaveText("0");
});

test("ForEach over a range grows and shrinks", async ({ page }) => {
  await open(page, "/structure", "foreach-range");
  const demo = tile(page, "foreach-range");
  await demo.getByRole("button", { name: "+" }).click();
  await expect(demo.locator(".item")).toHaveText(["0", "1", "2"]);
  await demo.getByRole("button", { name: "-" }).click();
  await demo.getByRole("button", { name: "-" }).click();
  await expect(demo.locator(".item")).toHaveText(["0"]);
});

test("nested ForEach", async ({ page }) => {
  await open(page, "/structure", "foreach-nested");
  const demo = tile(page, "foreach-nested");
  await demo.getByRole("button", { name: "Grow" }).click();
  await expect(demo.locator(".grid-row")).toHaveText(["000102", "101112", "202122"]);
  await demo.getByRole("button", { name: "Shrink" }).click();
  await expect(demo.locator(".grid-row")).toHaveText(["0001", "1011"]);
});

test(".id() resets child state", async ({ page }) => {
  await open(page, "/structure", "id-reset");
  const demo = tile(page, "id-reset");
  await demo.locator(".increment").click();
  await expect(demo.locator(".counter output")).toHaveText("1");
  await demo.locator(".reset").click();
  await expect(demo.locator(".counter output")).toHaveText("0");
});

test("AnyView keeps state across re-renders and swaps content types", async ({ page }) => {
  await open(page, "/structure", "any-view");
  const demo = tile(page, "any-view");

  await demo.locator(".increment").click();
  await demo.locator(".rerender").click();
  await expect(demo.locator(".counter output")).toHaveText("11");

  await demo.locator(".switch").click();
  await expect(demo.locator(".counter")).toHaveCount(0);
  await expect(demo.locator(".label")).toHaveText("Label 1");

  await demo.locator(".switch").click();
  await expect(demo.locator(".counter output")).toHaveText("10");
});
