import fs from "node:fs";
import { expect, test } from "@playwright/test";
import { apiGet, apiLogin, apiPost, attachMonitor, humanClick, humanType, monitor, snap } from "./helpers";

const BUYER = { email: "buyer@sudanmarket.local", password: "Buyer123!" };
const SELLER = { email: "seller@sudanmarket.local", password: "Seller123!" };
const FINANCE = { email: "finance@sudanmarket.local", password: "Finance123!" };

const TINY_PNG =
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==";

test("رحلة البائع الكاملة — Visual headed journey", async ({ page }, testInfo) => {
  test.setTimeout(8 * 60_000);
  const mon = monitor(page);
  let orderId = "";
  let sellerOrderId = "";
  const uniqueName = `منتج بصري ${Date.now()}`;

  try {
    // --- Setup through real APIs: a buyer order with an uploaded receipt, waiting for the seller.
    const buyerToken = await apiLogin(page, BUYER.email, BUYER.password);
    const sellerToken = await apiLogin(page, SELLER.email, SELLER.password);
    const store = await apiGet(page, "/seller/store", sellerToken);
    const products = await apiGet(page, "/public/products?size=50", buyerToken);
    const product = products.data.content.find(
      (p: { storeId: string; availableQty: number }) => p.storeId === store.data.id && p.availableQty > 2
    );
    expect(product, "منتج متاح من متجر البائع نفسه").toBeTruthy();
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
        deliveryAddress: "عنوان اختبار بصري",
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
        reference: `SELLER-VIS-${Date.now()}`,
        method: "BANK_TRANSFER",
      },
    });
    expect(upload.ok(), await upload.text()).toBeTruthy();

    // ---------------------------------------------------------------- UI journey
    await test.step("01 تسجيل دخول البائع وفتح لوحة البائع", async () => {
      await page.goto("/login");
      await humanType(page, page.getByLabel("البريد الإلكتروني"), SELLER.email);
      await humanType(page, page.getByLabel("كلمة المرور"), SELLER.password);
      await humanClick(page, page.locator("form").getByRole("button", { name: "دخول" }));
      await expect(page).toHaveURL(/\/seller/);
      await expect(page.getByRole("heading", { name: /لوحة البائع/ })).toBeVisible();
      await snap(page, testInfo, "seller-01-dashboard");
    });

    await test.step("02 استعراض المنتجات", async () => {
      await humanClick(page, page.getByRole("link", { name: "المنتجات والمخزون" }));
      await expect(page.getByRole("heading", { name: "المنتجات والمخزون" })).toBeVisible();
      await expect(page.getByRole("heading", { name: "منتجاتي" })).toBeVisible();
      await snap(page, testInfo, "seller-02-products");
    });

    await test.step("03 إضافة محصول جديد", async () => {
      await humanType(page, page.getByLabel("اسم المنتج"), uniqueName);
      await humanClick(page, page.getByLabel("الفئة"));
      await page.getByLabel("الفئة").selectOption({ index: 1 });
      await humanType(page, page.getByLabel("السعر (ج.س)"), "150");
      await humanType(page, page.getByLabel("الكمية الابتدائية"), "5");
      await humanType(page, page.getByLabel("وصف"), "منتج أُنشئ أثناء الاختبار البصري");
      await humanClick(page, page.getByRole("button", { name: "إنشاء مسودة" }));
      await expect(page.getByText("تم إنشاء المنتج كمسودة")).toBeVisible();
      await expect(page.getByText(uniqueName).first()).toBeVisible();
      await snap(page, testInfo, "seller-03-product-created");
    });

    await test.step("04-05 تعديل بيانات المحصول والسعر", async () => {
      await humanClick(page, page.getByRole("button", { name: "تعديل البيانات والسعر" }).first());
      await humanClick(page, page.getByPlaceholder("اسم المنتج"));
      await page.getByPlaceholder("اسم المنتج").press("Control+a");
      await page.getByPlaceholder("اسم المنتج").pressSequentially(`${uniqueName} محدث`, { delay: 60 });
      await humanClick(page, page.getByPlaceholder("السعر (ج.س)"));
      await page.getByPlaceholder("السعر (ج.س)").press("Control+a");
      await page.getByPlaceholder("السعر (ج.س)").pressSequentially("175", { delay: 100 });
      await humanClick(page, page.getByRole("button", { name: "حفظ", exact: true }));
      await expect(page.getByText("تم حفظ تعديلات المنتج")).toBeVisible();
      await expect(page.getByText(`${uniqueName} محدث`).first()).toBeVisible();
      await snap(page, testInfo, "seller-04-product-edited");
    });

    await test.step("05 تعديل المخزون", async () => {
      await humanClick(page, page.getByRole("button", { name: "تعديل المخزون" }).first());
      await humanType(page, page.getByPlaceholder("الفرق (+/-)"), "5");
      await humanType(page, page.getByPlaceholder("سبب التعديل (إلزامي)"), "جرد بصري");
      await humanClick(page, page.getByRole("button", { name: "تنفيذ" }));
      await expect(page.getByText("تم تعديل المخزون")).toBeVisible();
      await snap(page, testInfo, "seller-05-inventory-adjusted");
    });

    await test.step("06-08 مشاهدة الطلبات الجديدة وقبول الطلب", async () => {
      await humanClick(page, page.getByRole("link", { name: "طلباتي" }));
      await expect(page.getByRole("heading", { name: "طلبات البائع" })).toBeVisible();
      await expect(page.getByRole("button", { name: "قبول" }).first()).toBeVisible();
      await snap(page, testInfo, "seller-06-orders");
      await humanClick(page, page.getByRole("button", { name: "قبول" }).first());
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await snap(page, testInfo, "seller-07-order-accepted");
    });

    await test.step("09 متابعة حالة الدفع (اعتماد مالي حقيقي)", async () => {
      const financeToken = await apiLogin(page, FINANCE.email, FINANCE.password);
      const detail = await apiGet(page, `/orders/${orderId}`, buyerToken);
      const paymentId = detail.data.payments.at(-1).id;
      await apiPost(page, `/finance/payments/${paymentId}/verify`, financeToken);
      const after = await apiGet(page, `/orders/${orderId}`, buyerToken);
      expect(after.data.payments.at(-1).status).toBe("VERIFIED");
      await page.reload();
      await expect(page.locator("span").filter({ hasText: "مدفوع" }).first()).toBeVisible();
      await snap(page, testInfo, "seller-08-paid");
    });

    await test.step("10 تنفيذ التسليم", async () => {
      await humanClick(page, page.getByRole("button", { name: "بدء التجهيز" }).first());
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await humanClick(page, page.getByRole("button", { name: "جاهز للتسليم" }).first());
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await humanClick(page, page.getByRole("button", { name: "بدء التسليم" }).first());
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await snap(page, testInfo, "seller-09-in-delivery");
    });

    await test.step("11 متابعة حالة الطلب حتى الاكتمال", async () => {
      await page.request.post(`/api/v1/seller-orders/${sellerOrderId}/confirm-receipt`, {
        headers: { Authorization: `Bearer ${buyerToken}` },
      });
      await page.reload();
      await expect(page.locator("span").filter({ hasText: "مكتمل" }).first()).toBeVisible();
      await snap(page, testInfo, "seller-10-completed");
    });

    await test.step("12 مشاهدة المستحقات المالية", async () => {
      await humanClick(page, page.getByRole("link", { name: "الأرباح والتسويات" }));
      await expect(page.getByRole("heading", { name: "الأرباح والتسويات" })).toBeVisible();
      await expect(page.getByText("متاح للتسوية")).toBeVisible();
      await page.waitForTimeout(800);
      await snap(page, testInfo, "seller-11-earnings");
    });
  } finally {
    await attachMonitor(testInfo, mon);
  }
});
