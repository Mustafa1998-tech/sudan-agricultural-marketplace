import { expect, test } from "@playwright/test";
import { apiGet, apiLogin, attachMonitor, humanClick, humanType, monitor, snap } from "./helpers";

const ADMIN = { email: "admin@sudanmarket.local", password: "Admin123!" };

test("رحلة مدير المنصة — Visual headed journey", async ({ page }, testInfo) => {
  test.setTimeout(8 * 60_000);
  const mon = monitor(page);
  const stamp = Date.now();
  const email = `visual-admin-${stamp}@test.local`;
  const categoryName = `فئة بصرية ${stamp}`;

  try {
    // Setup: a throwaway user to manage from the UI.
    const register = await page.request.post("/api/v1/auth/register", {
      data: { fullName: "مستخدم بصري", email, password: "User1234!", desiredRole: "BUYER" },
    });
    expect(register.ok(), await register.text()).toBeTruthy();

    await test.step("01 تسجيل دخول مدير المنصة وفتح لوحة المنصة", async () => {
      await page.goto("/login");
      await humanType(page, page.getByLabel("البريد الإلكتروني"), ADMIN.email);
      await humanType(page, page.getByLabel("كلمة المرور"), ADMIN.password);
      await humanClick(page, page.locator("form").getByRole("button", { name: "دخول" }));
      await expect(page).toHaveURL(/\/admin\/platform/);
      await expect(page.getByRole("heading", { name: "لوحة المنصة" })).toBeVisible();
      await snap(page, testInfo, "admin-01-dashboard");
    });

    let adminToken = "";
    await test.step("02-03 إدارة المستخدمين: ترقية الدور ثم إعادته", async () => {
      adminToken = await apiLogin(page, ADMIN.email, ADMIN.password);
      const row = page.locator("tr").filter({ hasText: email });
      await expect(row).toBeVisible();
      await row.getByRole("combobox").selectOption("OPERATIONS_ADMIN");
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await page.waitForTimeout(700);
      let users = await apiGet(page, "/admin/users?size=50", adminToken);
      let managed = users.data.content.find((u: { email: string }) => u.email === email);
      expect(managed.role).toBe("OPERATIONS_ADMIN");
      await row.getByRole("combobox").selectOption("BUYER");
      await page.waitForTimeout(700);
      users = await apiGet(page, "/admin/users?size=50", adminToken);
      managed = users.data.content.find((u: { email: string }) => u.email === email);
      expect(managed.role).toBe("BUYER");
      await snap(page, testInfo, "admin-02-users");
    });

    await test.step("04 تفعيل/تعطيل حساب", async () => {
      const row = page.locator("tr").filter({ hasText: email });
      await humanClick(page, row.getByRole("button", { name: "تعطيل" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await page.waitForTimeout(700);
      let users = await apiGet(page, "/admin/users?size=50", adminToken);
      expect(users.data.content.find((u: { email: string }) => u.email === email).enabled).toBe(false);
      await humanClick(page, page.locator("tr").filter({ hasText: email }).getByRole("button", { name: "تفعيل" }));
      await page.waitForTimeout(700);
      users = await apiGet(page, "/admin/users?size=50", adminToken);
      expect(users.data.content.find((u: { email: string }) => u.email === email).enabled).toBe(true);
      await snap(page, testInfo, "admin-03-user-toggled");
    });

    await test.step("05 إدارة الفئات: إضافة وحذف", async () => {
      await humanType(page, page.getByPlaceholder("الاسم العربي"), categoryName);
      await humanType(page, page.getByPlaceholder("English name"), `Visual Category ${stamp}`);
      await humanClick(page, page.getByRole("button", { name: "إضافة" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      const chip = page.locator("li").filter({ hasText: categoryName });
      await expect(chip).toBeVisible();
      let categories = await apiGet(page, "/admin/categories", adminToken);
      expect(categories.data.some((c: { nameAr: string }) => c.nameAr === categoryName)).toBe(true);
      await humanClick(page, chip.getByRole("button", { name: `حذف الفئة ${categoryName}` }));
      await page.waitForTimeout(700);
      categories = await apiGet(page, "/admin/categories", adminToken);
      expect(categories.data.some((c: { nameAr: string }) => c.nameAr === categoryName)).toBe(false);
      await snap(page, testInfo, "admin-04-categories");
    });

    await test.step("06 إعدادات المنصة: تعديل القيمة ثم إرجاعها", async () => {
      const ttlInput = page.getByLabel("reservation_ttl_minutes");
      await humanClick(page, ttlInput);
      await ttlInput.press("Control+a");
      await ttlInput.pressSequentially("65", { delay: 120 });
      await humanClick(page, page.getByRole("button", { name: "حفظ الإعدادات" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await page.waitForTimeout(700);
      let settings = await apiGet(page, "/admin/settings", adminToken);
      expect(settings.data.reservation_ttl_minutes).toBe("65");

      const restored = page.getByLabel("reservation_ttl_minutes");
      await humanClick(page, restored);
      await restored.press("Control+a");
      await restored.pressSequentially("60", { delay: 120 });
      await humanClick(page, page.getByRole("button", { name: "حفظ الإعدادات" }));
      await page.waitForTimeout(700);
      settings = await apiGet(page, "/admin/settings", adminToken);
      expect(settings.data.reservation_ttl_minutes).toBe("60");
      await snap(page, testInfo, "admin-05-settings");
    });

    await test.step("07 مراجعة السجلات والإشعارات", async () => {
      await expect(page.getByRole("heading", { name: "سجل التدقيق" })).toBeVisible();
      await expect(page.getByText("CATEGORY_CREATED").first()).toBeVisible();
      await expect(page.getByText("SETTINGS_UPDATED").first()).toBeVisible();
      await humanClick(page, page.getByRole("link", { name: /الإشعارات/ }));
      await expect(page.getByRole("heading", { name: "الإشعارات" })).toBeVisible();
      await snap(page, testInfo, "admin-06-notifications");
    });
  } finally {
    await attachMonitor(testInfo, mon);
  }
});
