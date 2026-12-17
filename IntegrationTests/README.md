# Integration tests

Browser apps built with the Embedded Swift SDK and tested with Playwright.

- `KitchenSink`: a routed gallery of feature variations, for manual checking and tests.
- `WebComponents`: custom-element behavior.

```sh
pnpm install
pnpm exec playwright install chromium

pnpm dev:kitchen-sink # dev build + watch
pnpm test             # embedded release builds + all Playwright tests
pnpm exec playwright test --project kitchen-sink
```
