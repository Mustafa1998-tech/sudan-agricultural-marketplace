import fs from "node:fs";
import { expect, test } from "@playwright/test";
import {
  apiGet,
  apiLogin,
  apiPost,
  attachMonitor,
  humanClick,
  humanType,
  monitor,
  snap,
} from "./helpers";

const BUYER = { email: "buyer@sudanmarket.local", password: "Buyer123!" };
const SELLER = { email: "seller@sudanmarket.local", password: "Seller123!" };
const FINANCE = { email: "finance@sudanmarket.local", password: "Finance123!" };

test("رحلة المشتري الكاملة — Visual headed journey", async ({ page }, testInfo) => {
  const mon = monitor(page);
  let sellerOrderId = "";

  try {
    await test.step("01-02 فتح الصفحة الرئيسية ومشاهدة الواجهة", async () => {
      await page.goto("/");
      await expect(page.getByRole("heading", { name: "سوق السودان الزراعي" })).toBeVisible();
      await page.waitForTimeout(1500);
      await snap(page, testInfo, "01-home");
    });

    await test.step("03 الانتقال إلى تسجيل الدخول", async () => {
      await humanClick(page, page.getByRole("link", { name: "دخول", exact: true }));
      await expect(page).toHaveURL(/\/login/);
      await snap(page, testInfo, "02-login-page");
    });

    await test.step("04 تسجيل الدخول بحساب مشتري تجريبي", async () => {
      await humanType(page, page.getByLabel("البريد الإلكتروني"), BUYER.email);
      await humanType(page, page.getByLabel("كلمة المرور"), BUYER.password);
      await humanClick(page, page.locator("form").getByRole("button", { name: "دخول" }));
      await expect(page).toHaveURL(/\/buyer/);
      await expect(page.getByRole("heading", { name: /مرحباً/ })).toBeVisible();
      await snap(page, testInfo, "03-buyer-dashboard");
    });

    const token = (await page.evaluate(() => localStorage.getItem("sm_token"))) as string;
    const cart = await apiGet(page, "/cart", token);
    for (const item of cart.data.items ?? []) {
      await page.request.delete(`/api/v1/cart/items/${item.id}`, {
        headers: { Authorization: `Bearer ${token}` },
      });
    }

    await test.step("05 استعراض المنتجات", async () => {
      await humanClick(page, page.getByRole("link", { name: "المنتجات", exact: true }));
      await expect(page.getByRole("heading", { name: "البحث في المنتجات" })).toBeVisible();
      await page.waitForTimeout(800);
      await snap(page, testInfo, "04-search");
    });

    await test.step("06-07 فتح تفاصيل محصول ومراجعة السعر والكمية والبائع", async () => {
      const links = page.locator("a[href^='/products/']");
      await expect(links.first()).toBeVisible();
      const count = await links.count();
      let opened = false;
      for (let i = 0; i < count && !opened; i++) {
        await humanClick(page, links.nth(i));
        const addButton = page.getByRole("button", { name: /أضف إلى السلة/ });
        await addButton.waitFor({ state: "visible" });
        const availabilityText = await page.getByText(/الكمية المتاحة/).innerText();
        const available = Number(availabilityText.match(/\d+/)?.[0] ?? 0);
        if (available >= 2 && (await addButton.isEnabled())) {
          opened = true;
        } else {
          await page.goBack();
        }
      }
      expect(opened, "فتح منتجاً متاحاً منه قطعتان على الأقل").toBeTruthy();
      await expect(page.getByText(/الكمية المتاحة/)).toBeVisible();
      await expect(page.getByText(/ج\.س/).first()).toBeVisible();
      await expect(page.getByRole("heading", { name: "البائع" })).toBeVisible();
      await snap(page, testInfo, "05-product-detail");
    });

    await test.step("08-09 إدخال الكمية وإضافة المنتج إلى السلة", async () => {
      const quantity = page.getByRole("spinbutton");
      await humanClick(page, quantity);
      await quantity.press("Control+a");
      await quantity.pressSequentially("2", { delay: 150 });
      await humanClick(page, page.getByRole("button", { name: /أضف إلى السلة/ }));
      await expect(page.getByText("تمت إضافة المنتج إلى السلة")).toBeVisible();
      await snap(page, testInfo, "06-added-to-cart");
    });

    await test.step("10 مراجعة تفاصيل السلة", async () => {
      await humanClick(page, page.getByRole("link", { name: /^السلة/ }).first());
      await expect(page.getByRole("heading", { name: "السلة" })).toBeVisible();
      await page.waitForTimeout(800);
      await snap(page, testInfo, "07-cart");
    });

    await test.step("11-12 إنشاء الطلب ومشاهدة تأكيد الإنشاء", async () => {
      await humanClick(page, page.getByRole("link", { name: "إتمام الشراء" }));
      await expect(page.getByRole("heading", { name: "إتمام الشراء" })).toBeVisible();
      await humanType(page, page.getByLabel("اسم المستلم"), "مشتري تجريبي");
      await humanType(page, page.getByLabel("رقم الهاتف"), "+249900000000");
      await humanType(page, page.getByLabel("مدينة التسليم"), "دنقلا");
      await humanType(page, page.getByLabel("عنوان التسليم بالتفصيل"), "شارع النيل، مبنى 12");
      await humanClick(page, page.getByRole("button", { name: "تأكيد الطلب" }));
      await expect(page).toHaveURL(/\/buyer\/orders\/[0-9a-f-]+/);
      await expect(page.getByRole("heading", { name: /^طلب / })).toBeVisible();
      await snap(page, testInfo, "08-order-created");
    });

    const orderId = page.url().split("/").pop() as string;

    await test.step("13-14 الانتقال إلى طلباتي وفتح تفاصيل الطلب", async () => {
      await humanClick(page, page.getByRole("link", { name: "طلباتي" }));
      await expect(page.getByRole("heading", { name: "طلباتي" })).toBeVisible();
      await humanClick(page, page.locator(`a[href='/buyer/orders/${orderId}']`).first());
      await expect(page.getByRole("heading", { name: /^طلب / })).toBeVisible();
      await snap(page, testInfo, "09-order-detail");
    });

    await test.step("15 رفع إيصال التحويل", async () => {
      const receiptPath = testInfo.outputPath("receipt.png");
      fs.writeFileSync(
        receiptPath,
        Buffer.from(
          "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==",
          "base64"
        )
      );
      await page.locator("input[type=file]").setInputFiles(receiptPath);
      await humanType(page, page.getByPlaceholder("رقم الحوالة…"), `BANK-VISUAL-${Date.now()}`);
      await humanClick(page, page.getByRole("button", { name: "رفع الإيصال" }));
      await expect(page.getByText("تم رفع الإيصال، بانتظار المراجعة المالية")).toBeVisible();
      await expect(page.getByText("قيد مراجعة الإيصال")).toBeVisible();
      await snap(page, testInfo, "10-receipt-uploaded");
    });

    await test.step("16-17 متابعة حالة الطلب وتحديث حالة الدفع (اعتماد مالي حقيقي عبر API)", async () => {
      const sellerToken = await apiLogin(page, SELLER.email, SELLER.password);
      const financeToken = await apiLogin(page, FINANCE.email, FINANCE.password);
      const detail = await apiGet(page, `/orders/${orderId}`, token);
      sellerOrderId = detail.data.sellerOrders[0].id;
      const paymentId = detail.data.payments.at(-1).id;
      await apiPost(page, `/seller/orders/${sellerOrderId}/accept`, sellerToken);
      await apiPost(page, `/finance/payments/${paymentId}/verify`, financeToken);
      await page.reload();
      await expect(page.getByText("معتمد").first()).toBeVisible();
      await snap(page, testInfo, "11-payment-verified");
    });

    await test.step("18 متابعة التسليم (تجهيز ثم تسليم حقيقي عبر API)", async () => {
      const sellerToken = await apiLogin(page, SELLER.email, SELLER.password);
      await apiPost(page, `/seller/orders/${sellerOrderId}/preparing`, sellerToken);
      await apiPost(page, `/seller/orders/${sellerOrderId}/ready`, sellerToken);
      await apiPost(page, `/seller/orders/${sellerOrderId}/in-delivery`, sellerToken);
      await page.reload();
      await expect(page.getByRole("button", { name: "تأكيد الاستلام" })).toBeVisible();
      await snap(page, testInfo, "12-in-delivery");
    });

    await test.step("19-20 تأكيد استلام المحصول ومشاهدة النتيجة النهائية", async () => {
      await humanClick(page, page.getByRole("button", { name: "تأكيد الاستلام" }));
      await expect(page.getByText("تم تأكيد الاستلام")).toBeVisible();
      await expect(page.getByText("مكتمل").first()).toBeVisible();
      await page.waitForTimeout(1200);
      await snap(page, testInfo, "13-completed");
    });
  } finally {
    await attachMonitor(testInfo, mon);
  }
});
