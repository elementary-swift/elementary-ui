import { expect, open, test, tile } from "./kitchen-sink";

test("every page renders its cases", async ({ page }) => {
  await page.goto("/");
  await page.waitForFunction(() => (globalThis as any).__kitchenSinkReady === true);
  const links = page.locator(".sidebar a[data-page]");
  await expect(links).toHaveCount(9);

  for (const link of await links.all()) {
    const title = (await link.getAttribute("data-page"))!;
    await test.step(title, async () => {
      await link.click();
      await expect(page.locator("main h1")).toHaveText(title);
      await expect(link).toHaveAttribute("aria-current", "page");
      expect(await page.locator("[data-case]").count()).toBeGreaterThan(0);
    });
  }
});

test("a case's isolate link toggles showing it alone", async ({ page }) => {
  await open(page, "/transitions");
  const total = await page.locator("[data-case]").count();
  await tile(page, "slide").locator("a.isolate").click();
  await expect(page).toHaveURL(/\/transitions\?case=slide$/);
  await expect(page.locator("[data-case]")).toHaveCount(1);
  await tile(page, "slide").getByRole("link", { name: "show all" }).click();
  await expect(page).toHaveURL(/\/transitions$/);
  await expect(page.locator("[data-case]")).toHaveCount(total);
});

test("an unknown ?case= links back to all cases", async ({ page }) => {
  await page.goto("/transitions?case=nope");
  await page.getByRole("link", { name: "Show all" }).click();
  await expect(page).toHaveURL(/\/transitions$/);
  await expect(page.locator("[data-case]").nth(1)).toBeVisible();
});

test("unknown routes render not found", async ({ page }) => {
  await page.goto("/nope");
  await expect(page.locator("main h1")).toHaveText("Not found");
});
