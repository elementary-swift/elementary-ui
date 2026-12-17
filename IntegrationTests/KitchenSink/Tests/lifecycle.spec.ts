import { expect, open, test, tile } from "./kitchen-sink";

test("onAppear and onDisappear fire once per insertion", async ({ page }) => {
  await open(page, "/lifecycle", "appear");
  const demo = tile(page, "appear");
  await expect(demo.locator(".log")).toHaveText("appear");
  await demo.locator(".toggle").click();
  await demo.locator(".toggle").click();
  await expect(demo.locator(".log")).toHaveText("appear\ndisappear\nappear");
});

test("nested onAppear / onDisappear order", async ({ page }) => {
  await open(page, "/lifecycle", "appear-nested");
  const demo = tile(page, "appear-nested");
  await demo.locator(".toggle").click();
  await expect(demo.locator(".log")).toHaveText("parent appear\nchild appear");
  await demo.locator(".toggle").click();
  await expect(demo.locator(".log")).toHaveText(
    "parent appear\nchild appear\nchild disappear\nparent disappear"
  );
});

test("task is cancelled when its view is removed", async ({ page }) => {
  await open(page, "/lifecycle", "task");
  const demo = tile(page, "task");
  await expect(demo.locator(".log")).toHaveText("task started");
  await demo.locator(".toggle").click();
  await expect(demo.locator(".log")).toHaveText("task started\ntask cancelled");
});

test("task(id:) cancels and restarts when the id changes", async ({ page }) => {
  await open(page, "/lifecycle", "task-id");
  const demo = tile(page, "task-id");
  await expect(demo.locator(".log")).toHaveText("id 0 started");
  await demo.locator(".change-id").click();
  // the old task's cancellation and the new task's start may log in either order
  await expect
    .poll(async () => (await demo.locator(".log").textContent())!.split("\n").sort())
    .toEqual(["id 0 cancelled", "id 0 started", "id 1 started"]);
});
