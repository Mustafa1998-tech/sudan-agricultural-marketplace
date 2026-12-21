import fs from "node:fs";
import { expect, test } from "@playwright/test";
import { apiGet, apiLogin, apiPost, attachMonitor, humanClick, humanType, monitor, snap } from "./helpers";

const BUYER = { email: "buyer@sudanmarket.local", password: "Buyer123!" };
const FINANCE = { email: "finance@sudanmarket.local", password: "Finance123!" };
const OPS = { email: "ops@sudanmarket.local", password: "Ops123!" };
const TINY_PNG =
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==";

test("رحلة العمليات — Visual headed journey", async ({ page }, testInfo) => {
  test.setTimeout(10 * 60_000);
  const mon = monitor(page);
  const stamp = Date.now();
  const businessName = `بائع بصري ${stamp}`;
  const storeName = `متجر بصري ${stamp}`;
  const productName = `محصول بصري ${stamp}`;
  let sellerOrderId = "";
  let orderId = "";

  try {
    // ---------------- Setup (real APIs): a new seller awaiting verification
    const register = await page.request.post("/api/v1/auth/register", {
      data: {
        fullName: "بائع بصري",
        email: `visual-seller-${stamp}@test.local`,
        password: "Seller123!",
        accountType: "INDIVIDUAL",
        desiredRole: "SELLER",
      },
    });
    expect(register.ok(), await register.text()).toBeTruthy();
    const sellerToken = (await register.json()).data.accessToken;
    await apiPost(page, "/seller/onboarding", sellerToken, {
      businessName,
      description: "بائع أُنشئ أثناء الاختبار البصري",
      city: "دنقلا",
      contactPhone: "+249900000001",
    });

    // ---------------- UI journey
    await test.step("01 تسجيل دخول العمليات وفتح لوحة العمليات", async () => {
      await page.goto("/login");
      await humanType(page, page.getByLabel("البريد الإلكتروني"), OPS.email);
      await humanType(page, page.getByLabel("كلمة المرور"), OPS.password);
      await humanClick(page, page.locator("form").getByRole("button", { name: "دخول" }));
      await expect(page).toHaveURL(/\/admin\/ops/);
      await expect(page.getByRole("heading", { name: "لوحة العمليات" })).toBeVisible();
      await snap(page, testInfo, "ops-01-dashboard");
    });

    await test.step("02 اعتماد بائع جديد", async () => {
      const card = page.locator("div").filter({ hasText: businessName })
        .filter({ has: page.getByRole("button", { name: "اعتماد" }) }).last();
      await expect(card).toBeVisible();
      await humanClick(page, card.getByRole("button", { name: "اعتماد" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await snap(page, testInfo, "ops-02-seller-approved");
    });

    await test.step("03 مراجعة منتج ونشره", async () => {
      // The approved seller now creates a store, a product and submits it for review.
      const categories = await apiGet(page, "/public/categories", sellerToken);
      const categoryId = categories.data[0].id;
      await apiPost(page, "/seller/stores", sellerToken, {
        name: storeName,
        description: "متجر أُنشئ أثناء الاختبار البصري",
        city: "دنقلا",
        latitude: 19.17,
        longitude: 30.48,
      });
      const created = await apiPost(page, "/seller/products", sellerToken, {
        categoryId,
        name: productName,
        description: "منتج بصري للمراجعة",
        unit: "KG",
        priceMinor: 5000,
        initialStock: 10,
      });
      await apiPost(page, `/seller/products/${created.data.id}/submit`, sellerToken);

      await humanClick(page, page.getByRole("button", { name: "مراجعة المنتجات" }));
      const card = page.locator("div").filter({ hasText: productName })
        .filter({ has: page.getByRole("button", { name: "نشر" }) }).last();
      await expect(card).toBeVisible();
      await humanClick(page, card.getByRole("button", { name: "نشر" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await snap(page, testInfo, "ops-03-product-published");
    });

    await test.step("04-05 متابعة طلب ونزاع ثم حله", async () => {
      // Setup: buyer orders the published product, pays (verified), receives delivery, then disputes.
      const buyerToken = await apiLogin(page, BUYER.email, BUYER.password);
      const products = await apiGet(page, "/public/products?size=50", buyerToken);
      const product = products.data.content.find((p: { name: string }) => p.name === productName);
      expect(product, "المنتج المنشور ظاهر في السوق").toBeTruthy();
      const cart = await apiGet(page, "/cart", buyerToken);
      for (const item of cart.data.items ?? []) {
        await page.request.delete(`/api/v1/cart/items/${item.id}`, {
          headers: { Authorization: `Bearer ${buyerToken}` },
        });
      }
      await apiPost(page, "/cart/items", buyerToken, { productId: product.id, quantity: 1 });
      const checkout = await page.request.post("/api/v1/orders/checkout", {
        headers: { Authorization: `Bearer ${buyerToken}`, "Idempotency-Key": crypto.randomUUID() },
        data: {
          buyerName: "مشتري بصري",
          buyerPhone: "+249900000000",
          deliveryCity: "دنقلا",
          deliveryAddress: "عنوان بصري",
          paymentMethod: "BANK_TRANSFER",
        },
      });
      expect(checkout.ok()).toBeTruthy();
      const order = await checkout.json();
      orderId = order.data.id;
      sellerOrderId = order.data.sellerOrders[0].id;
      const receiptPath = testInfo.outputPath("receipt.png");
      fs.writeFileSync(receiptPath, Buffer.from(TINY_PNG, "base64"));
      const upload = await page.request.post(`/api/v1/orders/${orderId}/receipt`, {
        headers: { Authorization: `Bearer ${buyerToken}` },
        multipart: {
          file: { name: "receipt.png", mimeType: "image/png", buffer: fs.readFileSync(receiptPath) },
          reference: `OPS-VIS-${stamp}`,
          method: "BANK_TRANSFER",
        },
      });
      expect(upload.ok(), await upload.text()).toBeTruthy();
      await apiPost(page, `/seller/orders/${sellerOrderId}/accept`, sellerToken);
      const financeToken = await apiLogin(page, FINANCE.email, FINANCE.password);
      const detail = await apiGet(page, `/orders/${orderId}`, buyerToken);
      await apiPost(page, `/finance/payments/${detail.data.payments.at(-1).id}/verify`, financeToken);
      await apiPost(page, `/seller/orders/${sellerOrderId}/preparing`, sellerToken);
      await apiPost(page, `/seller/orders/${sellerOrderId}/ready`, sellerToken);
      await apiPost(page, `/seller/orders/${sellerOrderId}/in-delivery`, sellerToken);
      await apiPost(page, `/seller-orders/${sellerOrderId}/dispute`, buyerToken, {
        reason: "نزاع اختباري بصري: جودة المحصول",
      });

      await humanClick(page, page.getByRole("button", { name: "متابعة الطلبات" }));
      const disputeCard = page.locator("div").filter({ hasText: storeName })
        .filter({ has: page.getByRole("button", { name: "تنفيذ القرار" }) }).last();
      await expect(disputeCard).toBeVisible({ timeout: 15_000 });
      await page.waitForTimeout(500);
      await humanClick(page, disputeCard.getByPlaceholder("حيثيات القرار (إلزامي)"));
      await disputeCard.getByPlaceholder("حيثيات القرار (إلزامي)").pressSequentially(
        "تم التحقق من الأدلة وإتمام التسليم", { delay: 50 });
      await humanClick(page, disputeCard.getByRole("button", { name: "تنفيذ القرار" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await snap(page, testInfo, "ops-04-dispute-resolved");
    });

    await test.step("06 التحقق النهائي من Backend", async () => {
      const buyerToken = await apiLogin(page, BUYER.email, BUYER.password);
      const detail = await apiGet(page, `/orders/${orderId}`, buyerToken);
      expect(detail.data.sellerOrders[0].status).toBe("COMPLETED");
    });
  } finally {
    await attachMonitor(testInfo, mon);
  }
});
