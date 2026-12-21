import { defineConfig } from "@playwright/test";

/**
 * Visual (headed) configuration - a human can watch every mouse move, click and keystroke.
 * Run: npx playwright test -c playwright.visual.config.ts
 */
export default defineConfig({
  testDir: "./e2e-visual",
  timeout: 6 * 60_000,
  fullyParallel: false,
  workers: 1,
  retries: 0,
  reporter: [
    ["list"],
    ["html", { outputFolder: "playwright-report-visual", open: "never" }],
  ],
  outputDir: "test-results-visual",
  use: {
    baseURL: process.env.E2E_BASE_URL || "http://localhost:8080",
    headless: false,
    launchOptions: { slowMo: Number(process.env.SLOW_MO || 350) },
    video: "on",
    trace: "on",
    screenshot: "only-on-failure",
    locale: "ar",
    viewport: { width: 1366, height: 820 },
  },
  projects: [{ name: "chromium-visual", use: { browserName: "chromium" } }],
});
