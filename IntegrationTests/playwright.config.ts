import { defineConfig } from "@playwright/test";

const apps = [
  { name: "kitchen-sink", dir: "KitchenSink", port: 4175 },
  { name: "web-components", dir: "WebComponents", port: 4174 },
];

// Playwright starts every webServer, even for `--project <name>`; only serve the selected apps.
// Project filters are case-insensitive and may use `*` wildcards.
const selected = process.argv
  .flatMap((arg, i, args) => (arg === "--project" ? [args[i + 1]] : arg.startsWith("--project=") ? [arg.slice(10)] : []))
  .map((filter) => new RegExp(`^${filter.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replaceAll("*", ".*")}$`, "i"));
const matching = apps.filter(({ name }) => selected.some((filter) => filter.test(name)));
const served = matching.length ? matching : apps;

export default defineConfig({
  timeout: 30_000,
  use: { headless: true },
  projects: apps.map(({ name, dir, port }) => ({
    name,
    testDir: `./${dir}/Tests`,
    use: { baseURL: `http://127.0.0.1:${port}` },
  })),
  webServer: served.map(({ name, port }) => ({
    command: `pnpm preview:${name}`,
    port,
    reuseExistingServer: !process.env.CI,
    timeout: 120_000,
  })),
});
