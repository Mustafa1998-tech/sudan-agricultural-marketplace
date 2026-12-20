import { expect, test, type Page } from "@playwright/test";

const BUYER = { email: "buyer@sudanmarket.local", password: "Buyer123!" };
const BUYER2 = { email: "buyer2@sudanmarket.local", password: "Buyer123!" };

async function login(page: Page, email: string, password: string) {
  await page.goto("/login");
  await page.getByLabel("البريد الإلكتروني").fill(email);
  await page.getByLabel("كلمة المرور").fill(password);
  await page.getByRole("button", { name: "دخول", exact: true }).click();
}

async function clearCart(page: Page) {
  const token = await page.evaluate(() => localStorage.getItem("sm_token"));
  const response = await page.request.get("/api/v1/cart", { headers: { Authorization: `Bearer ${token}` } });
  const body = await response.json();
  for (const item of body.data?.items ?? []) {
    await page.request.delete(`/api/v1/cart/items/${item.id}`, { headers: { Authorization: `Bearer ${token}` } });
  }
}

test("E2E-01: guest browses the marketplace", async ({ page }) => {
  await page.goto("/");
  await expect(page.getByRole("heading", { name: "سوق السودان الزراعي" })).toBeVisible();
  await expect(page.getByRole("link", { name: "تصفح المنتجات" })).toBeVisible();
  await page.getByRole("link", { name: "المنتجات" }).first().click();
  await expect(page.getByRole("heading", { name: "البحث في المنتجات" })).toBeVisible();
});

test("E2E-02: buyer logs in, adds to cart and checks out", async ({ page }) => {
  await login(page, BUYER.email, BUYER.password);
  await expect(page).toHaveURL(/\/buyer/);
  await expect(page.getByRole("heading", { name: /مرحباً/ })).toBeVisible();
  await clearCart(page);

  await page.goto("/search");
  const productLinks = page.locator("a[href^='/products/']");
  await expect(productLinks.first()).toBeVisible();
  const count = await productLinks.count();
  let added = false;
  for (let i = 0; i < count && !added; i++) {
    await productLinks.nth(i).click();
    const addButton = page.getByRole("button", { name: /أضف إلى السلة/ });
    await addButton.waitFor({ state: "visible", timeout: 5000 }).catch(() => {});
    if (await addButton.isEnabled().catch(() => false)) {
      await addButton.click();
      await expect(page.getByText("تمت إضافة المنتج إلى السلة")).toBeVisible();
      added = true;
    } else {
      await page.goBack();
    }
  }
  expect(added, "found a product with available stock").toBeTruthy();

  await page.goto("/buyer/cart");
  await page.getByRole("link", { name: "إتمام الشراء" }).click();
  await expect(page.getByRole("heading", { name: "إتمام الشراء" })).toBeVisible();

  await page.getByLabel("اسم المستلم").fill("مشتري تجريبي");
  await page.getByLabel("مدينة التسليم").fill("دنقلا");
  await page.getByLabel("عنوان التسليم بالتفصيل").fill("شارع النيل، مبنى 12");
  await page.getByRole("button", { name: "تأكيد الطلب" }).click();
  await expect(page).toHaveURL(/\/buyer\/orders\/[0-9a-f-]+/);
  await expect(page.getByRole("heading", { name: "الدفع" })).toBeVisible();

  // Cleanup so the reservation does not leak into later runs.
  const orderId = page.url().split("/").pop() as string;
  const token = await page.evaluate(() => localStorage.getItem("sm_token"));
  await page.request.post(`/api/v1/orders/${orderId}/cancel`, {
    headers: { Authorization: `Bearer ${token}` },
  });
});

test("E2E-03: buyer cannot access the operations admin area", async ({ page }) => {
  await login(page, BUYER2.email, BUYER2.password);
  await expect(page).toHaveURL(/\/buyer/);
  await page.goto("/admin/ops");
  await expect(page.getByText("لا تملك صلاحية الوصول إلى هذه الصفحة")).toBeVisible();
});

test("E2E-04: seller sees only their own orders page", async ({ page }) => {
  await login(page, "seller@sudanmarket.local", "Seller123!");
  await expect(page).toHaveURL(/\/seller/);
  await page.getByRole("link", { name: "الطلبات" }).first().click();
  await expect(page.getByRole("heading", { name: "طلبات البائع" })).toBeVisible();
});
