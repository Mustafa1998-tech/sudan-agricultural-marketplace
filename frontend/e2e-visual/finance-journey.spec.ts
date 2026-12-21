import fs from "node:fs";
import { expect, test, type Page, type TestInfo } from "@playwright/test";
import { apiGet, apiLogin, apiPost, attachMonitor, humanClick, humanType, monitor, snap } from "./helpers";

const BUYER = { email: "buyer@sudanmarket.local", password: "Buyer123!" };
const SELLER = { email: "seller@sudanmarket.local", password: "Seller123!" };
const FINANCE = { email: "finance@sudanmarket.local", password: "Finance123!" };
const TINY_PNG =
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==";

interface OrderSetup {
  orderId: string;
  sellerOrderId: string;
  paymentId: string;
  buyerToken: string;
}

async function createOrderWithReceipt(page: Page, testInfo: TestInfo, label: string): Promise<OrderSetup> {
  const buyerToken = await apiLogin(page, BUYER.email, BUYER.password);
  const products = await apiGet(page, "/public/products?size=50", buyerToken);
  const product = products.data.content.find((p: { availableQty: number }) => p.availableQty > 1);
  expect(product, "منتج متاح").toBeTruthy();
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
  expect(checkout.ok(), await checkout.text()).toBeTruthy();
  const order = await checkout.json();
  const receiptPath = testInfo.outputPath(`receipt-${label}.png`);
  fs.writeFileSync(receiptPath, Buffer.from(TINY_PNG, "base64"));
  const upload = await page.request.post(`/api/v1/orders/${order.data.id}/receipt`, {
    headers: { Authorization: `Bearer ${buyerToken}` },
    multipart: {
      file: { name: "receipt.png", mimeType: "image/png", buffer: fs.readFileSync(receiptPath) },
      reference: `FIN-VIS-${label}-${Date.now()}`,
      method: "BANK_TRANSFER",
    },
  });
  expect(upload.ok(), await upload.text()).toBeTruthy();
  const payment = await upload.json();
  // The backend only lets finance verify payments once every seller order is accepted.
  const sellerToken = await apiLogin(page, SELLER.email, SELLER.password);
  await apiPost(page, `/seller/orders/${order.data.sellerOrders[0].id}/accept`, sellerToken);
  return {
    orderId: order.data.id,
    sellerOrderId: order.data.sellerOrders[0].id,
    paymentId: payment.data.id,
    buyerToken,
  };
}

test("رحلة المالية — Visual headed journey", async ({ page }, testInfo) => {
  test.setTimeout(12 * 60_000);
  const mon = monitor(page);
  let toVerify: OrderSetup;
  let toReject: OrderSetup;
  let settlementId = "";

  try {
    // ---- Setup through real APIs
    toVerify = await createOrderWithReceipt(page, testInfo, "verify");
    toReject = await createOrderWithReceipt(page, testInfo, "reject");
    const financeToken = await apiLogin(page, FINANCE.email, FINANCE.password);
    const sellerToken = await apiLogin(page, SELLER.email, SELLER.password);

    // Reject any older open settlement so this run's settlement is the only one in the queue.
    const openSettlements = await apiGet(page, "/finance/settlements?status=REQUESTED&size=50", financeToken);
    for (const settlement of openSettlements.data.content) {
      await apiPost(page, `/finance/settlements/${settlement.id}/reject`, financeToken, { reason: "تنظيف اختبار بصري" });
    }

    // ---- UI journey
    await test.step("01 تسجيل دخول المالية وفتح لوحة المالية", async () => {
      await page.goto("/login");
      await humanType(page, page.getByLabel("البريد الإلكتروني"), FINANCE.email);
      await humanType(page, page.getByLabel("كلمة المرور"), FINANCE.password);
      await humanClick(page, page.locator("form").getByRole("button", { name: "دخول" }));
      await expect(page).toHaveURL(/\/admin\/finance/);
      await expect(page.getByRole("heading", { name: "لوحة المالية" })).toBeVisible();
      await snap(page, testInfo, "finance-01-dashboard");
    });

    await test.step("02-05 قائمة الإيصالات، فتح الإيصال، مراجعة البيانات، اعتماد الدفع", async () => {
      const shortId = toVerify.orderId.slice(0, 8);
      const card = page.locator("div").filter({ hasText: shortId })
        .filter({ has: page.getByRole("button", { name: "اعتماد" }) }).last();
      await expect(card).toBeVisible();

      const [popup] = await Promise.all([
        page.context().waitForEvent("page"),
        humanClick(page, card.getByRole("button", { name: "عرض الإيصال" })),
      ]);
      await popup.waitForLoadState("domcontentloaded");
      expect(popup.url()).toContain("localhost:9000");
      await page.waitForTimeout(800);
      await popup.close();

      await humanClick(page, card.getByRole("button", { name: "اعتماد" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      const after = await apiGet(page, `/orders/${toVerify.orderId}`, toVerify.buyerToken);
      expect(after.data.payments.at(-1).status).toBe("VERIFIED");
      await snap(page, testInfo, "finance-02-payment-verified");
    });

    await test.step("06 رفض الدفع بسبب موثق", async () => {
      const shortId = toReject.orderId.slice(0, 8);
      const reasonInput = page.getByPlaceholder("سبب الرفض (يُستخدم عند الرفض)");
      await humanType(page, reasonInput, "بيانات الإيصال غير مطابقة — اختبار بصري");
      const card = page.locator("div").filter({ hasText: shortId })
        .filter({ has: page.getByRole("button", { name: "رفض" }) }).last();
      await expect(card).toBeVisible();
      await humanClick(page, card.getByRole("button", { name: "رفض" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      const after = await apiGet(page, `/orders/${toReject.orderId}`, toReject.buyerToken);
      expect(after.data.payments.at(-1).status).toBe("REJECTED");
      await snap(page, testInfo, "finance-03-payment-rejected");
    });

    await test.step("07-08 عرض القيود المالية ومراجعة Debit/Credit", async () => {
      const summaryText = page.getByText(/مدين: .* دائن:/);
      await expect(summaryText).toBeVisible();
      await expect(page.getByText(/متوازن/)).toBeVisible();
      await expect(page.locator("table").first().getByText("CASH_CLEARING").first()).toBeVisible();
      const summary = await apiGet(page, "/finance/ledger/summary", financeToken);
      expect(summary.data.balanced).toBe(true);
      expect(summary.data.totalDebits).toBe(summary.data.totalCredits);
      await snap(page, testInfo, "finance-04-ledger");
    });

    await test.step("09-10 مستحقات البائع وعمولة المنصة", async () => {
      const summary = await apiGet(page, "/finance/ledger/summary", financeToken);
      const commission = summary.data.accounts.find((a: { accountCode: string }) =>
        a.accountCode === "COMMISSION_INCOME");
      expect(commission, "حساب عمولة المنصة موجود").toBeTruthy();
      expect(commission.creditMinor).toBeGreaterThan(0);
      const payable = summary.data.accounts.filter((a: { accountCode: string }) =>
        a.accountCode.startsWith("SELLER_PAYABLE:"));
      expect(payable.length).toBeGreaterThan(0);
      await snap(page, testInfo, "finance-05-accounts");
    });

    await test.step("11-14 عرض التسويات وإتمام تسوية بائع", async () => {
      // Get the seller a payable balance: complete the verified order end-to-end.
      const sellerToken = await apiLogin(page, SELLER.email, SELLER.password);
      await apiPost(page, `/seller/orders/${toVerify.sellerOrderId}/accept`, sellerToken).catch(() => undefined);
      // The payment is already verified; seller order may still need acceptance first - reorder if needed.
      const detail = await apiGet(page, `/orders/${toVerify.orderId}`, toVerify.buyerToken);
      if (detail.data.sellerOrders[0].status === "PENDING") {
        await apiPost(page, `/seller/orders/${toVerify.sellerOrderId}/accept`, sellerToken);
      }
      await apiPost(page, `/seller/orders/${toVerify.sellerOrderId}/preparing`, sellerToken);
      await apiPost(page, `/seller/orders/${toVerify.sellerOrderId}/ready`, sellerToken);
      await apiPost(page, `/seller/orders/${toVerify.sellerOrderId}/in-delivery`, sellerToken);
      await apiPost(page, `/seller-orders/${toVerify.sellerOrderId}/confirm-receipt`, toVerify.buyerToken);
      const requested = await apiPost(page, "/seller/settlements", sellerToken, { notes: "تسوية بصرية" });
      settlementId = requested.data.id;

      await page.reload();
      await page.getByRole("combobox").last().selectOption("REQUESTED");
      const card = page.locator("div").filter({ has: page.getByRole("button", { name: "اعتماد" }) }).last();
      await expect(card).toBeVisible();
      await humanClick(page, card.getByRole("button", { name: "اعتماد" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();

      await page.getByRole("combobox").last().selectOption("APPROVED");
      const approvedCard = page.locator("div").filter({ has: page.getByRole("button", { name: "بدء التنفيذ" }) }).last();
      await expect(approvedCard).toBeVisible();
      await humanClick(page, approvedCard.getByRole("button", { name: "بدء التنفيذ" }));
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();

      await page.getByRole("combobox").last().selectOption("PROCESSING");
      await humanType(page, page.getByPlaceholder("مرجع التحويل البنكي"), `BANK-FIN-${Date.now()}`);
      await humanClick(page, page.getByRole("button", { name: "تسجيل التحويل وإغلاق التسوية" }).last());
      await expect(page.getByText("تم تنفيذ الإجراء")).toBeVisible();
      await snap(page, testInfo, "finance-06-settlement-completed");
    });

    await test.step("15 التحقق النهائي من سلامة الدفتر", async () => {
      const summary = await apiGet(page, "/finance/ledger/summary", financeToken);
      expect(summary.data.balanced).toBe(true);
      const settlements = await apiGet(page, `/finance/settlements?status=COMPLETED&size=50`, financeToken);
      expect(settlements.data.content.some((s: { id: string }) => s.id === settlementId)).toBe(true);
    });
  } finally {
    await attachMonitor(testInfo, mon);
  }
});
