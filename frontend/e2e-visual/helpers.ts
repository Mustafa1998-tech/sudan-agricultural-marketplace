import { expect, type Locator, type Page, type TestInfo } from "@playwright/test";

/**
 * Human-speed helpers: the mouse travels to the target in small steps before
 * clicking, and text is typed character by character.
 */
export async function humanClick(page: Page, locator: Locator) {
  await locator.waitFor({ state: "visible" });
  await locator.scrollIntoViewIfNeeded();
  const box = await locator.boundingBox();
  if (!box) throw new Error("Element has no bounding box (not visible?)");
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2, { steps: 25 });
  await page.waitForTimeout(200);
  await page.mouse.down();
  await page.waitForTimeout(90);
  await page.mouse.up();
  await page.waitForTimeout(250);
}

export async function humanType(page: Page, locator: Locator, text: string) {
  await humanClick(page, locator);
  await locator.pressSequentially(text, { delay: 80 });
}

export interface Monitor {
  consoleErrors: string[];
  pageErrors: string[];
  failedRequests: string[];
  badResponses: string[];
}

export function monitor(page: Page): Monitor {
  const result: Monitor = { consoleErrors: [], pageErrors: [], failedRequests: [], badResponses: [] };
  page.on("console", (message) => {
    if (message.type() === "error") result.consoleErrors.push(message.text());
  });
  page.on("pageerror", (error) => result.pageErrors.push(error.message));
  page.on("requestfailed", (request) =>
    result.failedRequests.push(`${request.method()} ${request.url()} - ${request.failure()?.errorText}`)
  );
  page.on("response", (response) => {
    if (response.status() >= 400) {
      result.badResponses.push(`${response.status()} ${response.request().method()} ${response.url()}`);
    }
  });
  return result;
}

export async function attachMonitor(testInfo: TestInfo, result: Monitor) {
  const fs = await import("node:fs");
  for (const [name, data] of Object.entries(result)) {
    const path = testInfo.outputPath(`monitor-${name}.json`);
    fs.writeFileSync(path, JSON.stringify(data, null, 2));
    await testInfo.attach(`monitor-${name}`, { path, contentType: "application/json" });
  }
}

export async function snap(page: Page, testInfo: TestInfo, name: string) {
  const path = testInfo.outputPath(`screen-${name}.png`);
  await page.screenshot({ path, fullPage: false });
  await testInfo.attach(`screen-${name}`, { path, contentType: "image/png" });
}

export async function apiLogin(page: Page, email: string, password: string): Promise<string> {
  const response = await page.request.post("/api/v1/auth/login", { data: { email, password } });
  expect(response.ok(), `login API for ${email}`).toBeTruthy();
  const body = await response.json();
  return body.data.accessToken as string;
}

export async function apiPost(page: Page, path: string, token: string, data?: unknown) {
  const response = await page.request.post(`/api/v1${path}`, {
    headers: { Authorization: `Bearer ${token}` },
    data,
  });
  if (!response.ok()) {
    throw new Error(`API POST ${path} failed: ${response.status()} ${await response.text()}`);
  }
  return response.json();
}

export async function apiGet(page: Page, path: string, token: string) {
  const response = await page.request.get(`/api/v1${path}`, {
    headers: { Authorization: `Bearer ${token}` },
  });
  if (!response.ok()) {
    throw new Error(`API GET ${path} failed: ${response.status()} ${await response.text()}`);
  }
  return response.json();
}
