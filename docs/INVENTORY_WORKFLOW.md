# Inventory Workflow — سير المخزون والحجز

> Phase 0 — توثيق فقط. المخزون على مستوى كل Product/SKU لكل بائع (Seller-owned). لا حجز عند الإضافة للسلة؛ الحجز يبدأ عند بدء Checkout فقط.
>
> مرتبط بـ: [Order State Machine](ORDER_STATE_MACHINE.md) · [Payment State Machine](PAYMENT_STATE_MACHINE.md) · [Exception Scenarios](EXCEPTION_SCENARIOS.md) · [E2E Test Scenarios](E2E_TEST_SCENARIOS.md) (D/H/I)

## 1. التعريفات والمعادلة الحاكمة (Invariant)

لكل (Seller, Product/SKU):

| المصطلح | التعريف الدقيق |
|---|---|
| `stock_total` | إجمالي الكمية المستلمة/المعرّفة للمخزون (Gross received quantity). لا ينقص عند البيع؛ ينقص فقط بتسوية/تلف/تعديل يدوي موثّق (Scenario 9) |
| `stock_reserved` | الكمية المحجوزة حالياً لطلبات غير مكتملة التسليم (مجموع كميات بنود Seller Orders في حالات الحجز: Pending..InDelivery/Disputed قبل التسليم) |
| `stock_sold` | الكمية المباعة تراكمياً بعد تأكيد التسليم (Completed) — عداد تدقيقي لا ينقص إلا بقيود عكسية موثقة (قرار نزاع/رد) |
| `stock_available` (Derived) | الكمية المتاحة فعلياً للشراء/الحجز الجديد |

**المعادلة الحاكمة (ملزمة في كل Transaction):**

```
stock_available = stock_total - stock_reserved - stock_sold
CHECK: stock_available >= 0   ⇔   stock_reserved + stock_sold <= stock_total
CHECK: stock_reserved >= 0 AND stock_sold >= 0 AND stock_total >= 0
```

- `stock_available` قيمة مشتقة (Generated/Computed أو تُحسب عند القراءة من الحقول الثلاثة) — لا تُخزَّن كمصدر حقيقة مستقل يسمح بالانحراف.
- عند التسليم المؤكد: `reserved -= qty` و`sold += qty` فـ `available` لا يتغير (التغيّر كان عند الحجز).
- عند تحرير حجز (إلغاء/رفض/انتهاء): `reserved -= qty` فـ `available` يزيد.
- عند تعديل يدوي: `total` يتغير بالفارق الموثّق فقط (مع CHECK أن `available` الجديد >= 0).

## 2. مدد الحجز (PROPOSED — Q-04)

- **Q-04 (قرار مطلوب، غير محسوم):** مدة الحجز. القيمة المقترحة للنقاش: **30–120 دقيقة** من بدء Checkout (أو من `AwaitingPayment`). لا تُقدَّم أي قيمة كحقيقة قانونية/تشغيلية نهائية قبل اعتمادها.
- إلى حين الاعتماد: يُعرَّف الحقل `reserve_expires_at` في كل Reservation ولا يُفترض سلوك انتهاء مخالف لما في هذا المستند.
- الاعتماد يشمل: بدء العدّ (Checkout Start؟)، التمديد عند رفع إيصال قيد المراجعة؟، السلوك عند `PendingVerification` (هل يتوقف العدّ؟ مقترح: يتوقف أثناء المراجعة المالية — Q-07)، والمهلة بعد الرفض.

## 3. مخطط تدفق الحجز (Mermaid)

```mermaid
flowchart TD
    A[Add to Cart - بدون حجز] --> B[Checkout Start]
    B --> C{Pessimistic Lock + فحص Available}
    C -->|متوفر| D[إنشاء Reservation + reserved+=qty]
    C -->|غير متوفر| E[رفض ERR_OUT_OF_STOCK]
    D --> F{مسار الطلب}
    F -->|دفع معتمد ثم تسليم مؤكد| G[reserved-=qty و sold+=qty]
    F -->|رفض بائع / إلغاء / انتهاء| H[تحرير الحجز reserved-=qty]
    G --> I[Completed - استحقاق تسوية]
    H --> J[Available يعود للبيع]
    K[Expiration Job دوري Idempotent] --> D
    K -.->|منتهٍ وغير ممدد| H
```

## 4. السيناريوهات العشرة — DB Effects

### S1. إضافة إلى السلة (Add to Cart) — NO reservation

- لا قفل مخزون، لا تعديل `reserved`. السلة حالة عند المشتري (DB أو Client) تُتحقق منها الكميات عند Checkout فقط.
- قد تُعرض `available` لحظة الإضافة للإرشاد فقط (غير مضمون).

### S2. بدء Checkout (Checkout Start) — Reserve

- Transaction: `SELECT ... FOR UPDATE` على صفوف المخزون المعنية بترتيب ثابت (لمنع Deadlock)، فحص `available >= qty` لكل بند.
- نجاح: إنشاء سجلات `reservations` (Parent/Seller Order, Product, qty, `expires_at`, status=Active) و`stock_reserved += qty`. إنشاء Parent/Seller Orders بنفس Transaction.
- فشل بند واحد = Rollback الكل (`ERR_OUT_OF_STOCK` مع بيان البند الناقص)، لا حجز جزئي صامت.

### S3. شراء متزامن للوحدة الأخيرة (Concurrent Buy of Last Unit)

- طلبان متزامنان على آخر وحدة (`available=1`): قفل تشاؤمي (Pessimistic Lock) على صف المخزون يسرّي الثاني؛ الأول يحجز (`available` يصبح 0)، الثاني يفشل بـ `ERR_OUT_OF_STOCK` (HTTP 409) دون حجز.
- ممنوع الحلول التفاؤلية وحدها هنا (Postgres/MariaDB + `SELECT FOR UPDATE` في Transaction قصيرة). إعادة محاولة Deadlock محدودة بسقف صغير مع Backoff ثم `ERR_CONFLICT` للمشتري.

### S4. انتهاء الحجز (Reservation Expiry) — Idempotent Job

- Job دوري (Scheduler في Backend) يمسح `reservations WHERE status=Active AND expires_at < now()` على دفعات مقيدة الحجم.
- لكل حجز منتهٍ: قفل صف الحجز الفرعي، تحقق أن الطلب لم يتقدم/لم يُمدَّد، تحرير (`reserved -= qty`)، تعليم Reservation=Expired، وإلغاء/تعليم Seller Order المرتبط حسب حالته (مقترح: `Cancelled` بسبب `RESERVATION_EXPIRED` عند انتهاء قبل الدفع؛ ما بعد رفع إيصال قيد المراجعة انظر Q-04/Q-07).
- **Idempotent:** إعادة تشغيل الـ Job على نفس الحجز لا تحرّر مرتين (شرط الحالة Active + قفل الصف في نفس Transaction). Job متزامن آخر يرى الحالة محدّثة فيتخطى.

### S5. فشل/رفض الدفع (Payment Failure / Reject)

- عند `Rejected` (رفض إيصال): الحجز لا يُحرَّر فوراً — يبقى لمهلة إعادة الرفع (مقترح) ثم ينتهي طبيعياً (S4).
- عند فشل نهائي/Expired: **مقترح: تحرير الحجز** عند بلوغ Terminal Failure (لا اعتماد ممكن)، مع إلغاء الطلب بمسبب `PAYMENT_FAILED/EXPIRED`.
- **Q (ضمن Q-07):** اعتماد قاعدة تحرير عند Terminal Failure مقابل الإبقاء لمهلة أطول؛ وموقف `PendingVerification` (تجميد العدّ).

### S6. إلغاء الطلب (Order Cancelled)

- إن لم يُسلَّم (غير نهائي قبل `Completed`): تحرير حجز Seller Orders الملغاة فقط (`reserved -= qty`). Parent المُفرغ جزئياً يبقى لبنوده الأخرى.
- إلغاء بعد التسليم مستحيل مخزونياً — يتحول إلى Dispute/Refund (قرار، Q-14) بلا إعادة مخزون تلقائية.

### S7. رفض البائع (Seller Rejects)

- تحرير حجز بنود Seller Order المرفوض فقط في نفس Transaction الرفض؛ بقية Seller Orders في Parent لا تتأثر مخزونياً.

### S8. تأكيد التسليم (Delivery Confirmed)

- انتقال Seller Order إلى `Completed`: لكل بند `reserved -= qty`, `sold += qty` في نفس Transaction الإتمام. `available` لا يتغير. استحقاق تسوية البائع يُحتسب لاحقاً (Settlement).

### S9. تعديل يدوي (Manual Adjustment)

- فاعل: `SELLER` على مخزونه فقط، أو `OPERATIONS_ADMIN` (مع رقابة مزدوجة مقترحة لقيم كبيرة — Q تشغيلي).
- إلزامي: `reason` من Catalog (استلام جديد، تلف، سرقة/فقد، تصحيح إدخال، إرجاع مورد) + كمية التعديل (تُسجَّل كـ Adjustment delta على `stock_total`).
- الأثر: `stock_total += delta` مع CHECK بقاء `available >= 0`؛ إن خالف (خفض total دون available) يُرفض (`ERR_ADJUSTMENT_INVALID`) ما لم يُحرَّر حجز مرتبط أولاً بقرار موثّق.
- Audit كامل: actor, before/after (total/reserved/sold/available), reason, timestamp. لا تعديل صامت على `reserved/sold` من هذه الواجهة.

### S10. تعديل كمية السلة/Checkout أو تعديل البائع للكمية المعروضة

- تعديل كمية في السلة قبل Checkout: لا أثر مخزوني (S1)؛ يُعاد الفحص عند Checkout.
- تعديل كمية طلب بعد الحجز: غير مسموح على طلب قائم — الإلغاء يعيد الشراء (لا Patch صامت على المحجوز).
- تعديل `SELLER` لكمية منتجه المعروض (Product Stock Edit): يُترجم إلى Adjustment من نوع S9 على `stock_total` (الرصيد الإجمالي) مع CHECK؛ انظر PRODUCT_MODERATION_WORKFLOW لقواعد النشر.

## 5. جدول DB Effects موجز لكل سيناريو

| # | Scenario | `stock_total` | `stock_reserved` | `stock_sold` | Reservation Record | Lock | Idempotent؟ |
|---|---|---|---|---|---|---|---|
| S1 | Add to Cart | — | — | — | لا يوجد | لا | نعم (لا أثر) |
| S2 | Checkout Start | — | `+= qty` | — | Active, `expires_at` | `FOR UPDATE` | بنفس Idempotency-Key |
| S3 | Last Unit ×2 | — | الأول `+=1`، الثاني فشل | — | Active للأول فقط | `FOR UPDATE` | الثاني `ERR_OUT_OF_STOCK` |
| S4 | Expiry Job | — | `-= qty` | — | Expired | قفل الصف الفرعي | نعم |
| S5 | Payment Reject/Terminal Fail | — | يُبقى عند Reject، `-=` عند Terminal (مقترح) | — | حسب الحالة | Transaction الدفع | نعم |
| S6 | Order Cancelled | — | `-= qty` (غير مسلَّم) | — | Released | Transaction الإلغاء | نعم |
| S7 | Seller Rejects | — | `-= qty` للفرعي فقط | — | Released | Transaction الرفض | نعم |
| S8 | Delivery Confirmed | — | `-= qty` | `+= qty` | Fulfilled | Transaction الإتمام | نعم |
| S9 | Manual Adjustment | `+= delta` (موثّق) | — (بالشرط) | — | لا يوجد (Adjustment Record) | قفل صف المخزون | بمفتاح/مرجع التعديل |
| S10 | Qty/Product Edit | انظر S9 | — قبل Checkout | — | لا يوجد قبل Checkout | عند Checkout فقط | نعم |

## 6. منع البيع الزائد (Overselling Prevention) و CHECK Constraints

```sql
-- مقترح مخطط (Phase 1 يُكيَّف مع DB المعتمدة)؛ الأساس المفاهيمي ملزم:
ALTER TABLE inventory
  ADD CONSTRAINT chk_inv_nonneg
    CHECK (stock_total >= 0 AND stock_reserved >= 0 AND stock_sold >= 0),
  ADD CONSTRAINT chk_inv_available
    CHECK (stock_reserved + stock_sold <= stock_total);
-- stock_available = stock_total - stock_reserved - stock_sold  (derived, لا يُكتب مستقلاً)
CREATE UNIQUE INDEX uq_active_reservation ON reservations(order_item_id) WHERE status = 'Active';
```

- All writes داخل Transaction مع `SELECT ... FOR UPDATE` على صف المخزون بترتيب `product_id` ثابت صاعداً (تقليل Deadlock).
- لا تحديث أعمى (Blind Update) على `reserved/sold` دون قراءة الحالة تحت قفل.
- حجز جزئي ممنوع: إما كل بنود Checkout تُحجز أو لا شيء (Rollback).
- الـ Job والطلبات المتزامنة تتنافس على نفس القفل؛ لا مسار خلفي يتجاوز القيدين أعلاه.

## 7. أسئلة قرار مفتوحة

- **Q-04:** مدة الحجز (مقترح للنقاش: 30–120 دقيقة) ونقطة بدء العدّ وتمديده أثناء `PendingVerification`.
- **Q-07:** قاعدة تحرير المخزون عند رفض/فشل الدفع النهائي ومهلة إعادة الرفع.
- سلوك الحجز أثناء `Disputed` بعد التسليم الجزئي (قرار نزاع، Q-14).
- الرقابة المزدوجة على التعديلات اليدوية الكبيرة (قيمة عتبة مقترحة تشغيلياً).
