# Order State Machine — آلة حالات الطلب

> Phase 0 — توثيق فقط (docs only)، لا كود. حالة الطلب تتغير عبر API فقط من Backend؛ لا يجوز لأي Frontend تعديل الحالة مباشرة في قاعدة البيانات.
>
> الأدوار المعتمدة (Canonical Roles): `GUEST`, `BUYER`, `BUSINESS_BUYER`, `SELLER`, `OPERATIONS_ADMIN`, `FINANCIAL_ADMIN`, `PLATFORM_ADMIN`.
>
> مستندات مرتبطة: [Inventory Workflow](INVENTORY_WORKFLOW.md) · [Payment State Machine](PAYMENT_STATE_MACHINE.md) · [Notification Matrix](NOTIFICATION_MATRIX.md) · [Exception Scenarios](EXCEPTION_SCENARIOS.md)

## 1. المفاهيم الأساسية

| المفهوم | التعريف |
|---|---|
| Parent Order (الطلب الأب) | طلب واحد يُنشأ عند Checkout يجمع مشتريات المشتري من بائعين مختلفين، وهو ما يراه المشتري ويرتبط به الدفع على مستوى الطلب الكلي |
| Seller Order (طلب البائع) | طلب فرعي لكل بائع داخل Parent Order؛ هو وحدة قبول/رفض البائع وتجهيز وتسليم البضائع الخاصة به |
| Derivation (الاشتقاق) | حالة Parent Order تُشتق تلقائياً من حالات Seller Orders التابعة له في نفس Transaction؛ لا تُضبط يدوياً من المستخدم |

- كل Seller Order له state machine مستقلة بالحالات أدناه.
- Parent Order له snapshot مُخزّن من الحالة المشتقة لأغراض الاستعلام والعرض، ويُعاد حسابه عند كل تغيّر في أي Seller Order تابع.
- الدفع مرتبط بـ Parent Order (انظر [PAYMENT_STATE_MACHINE.md](PAYMENT_STATE_MACHINE.md)).

## 2. حالات Seller Order

`Pending`, `Accepted`, `Rejected`, `AwaitingPayment`, `Paid`, `Preparing`, `ReadyForDelivery`, `InDelivery`, `Completed`, `Cancelled`, `Refunded`, `Disputed`

حالات نهائية (Terminal) مقترحة: `Rejected`, `Completed`, `Cancelled`, `Refunded` — ولا انتقال خارجها إلا لمعالجة `Disputed`/`Refunded` بقرار موثّق (انظر Q-14 في نهاية المستند).

## 3. جدول الانتقالات الكامل — Seller Order

| Current | Next | Actor / Role | Preconditions | Backend Operation | DB Changes | Inventory Impact | Payment Impact | Notifications | Audit Event | Failure Handling |
|---|---|---|---|---|---|---|---|---|---|---|
| — (لا يوجد) | `Pending` | `BUYER` / `BUSINESS_BUYER` (عبر Checkout API) | Cart غير فارغ؛ المنتجات منشورة؛ العنوان مكتمل؛ Idempotency-Key جديد | إنشاء Parent Order + Seller Order لكل بائع + سطور البنود | Insert `parent_orders`, `seller_orders`, `order_items` (سعر/كمية snapshot) | حجز مخزون لكل بند (انظر INVENTORY_WORKFLOW: Checkout Start) | إنشاء Payment بـ `Initiated` مرتبط بـ Parent | In-App للمشتري: تم استلام الطلب | `ORDER_CREATED` | فشل أي خطوة = Rollback كامل؛ لا طلب جزئي؛ إعادة المحاولة بنفس Idempotency-Key تُعيد نفس الطلب |
| `Pending` | `Accepted` | `SELLER` (مالك Seller Order فقط) | Seller في حالة Approved؛ Seller Order ملكه؛ لم ينتهِ الحجز | قبول الطلب الفرعي | Update `seller_orders.status`, `accepted_at` | لا تغيير (الحجز قائم) | لا تغيير | In-App للمشتري: قَبِل البائع طلبك | `SELLER_ORDER_ACCEPTED` | رفض متزامن = `ERR_STATE_CONFLICT` (409)؛ لا تغيير حالة |
| `Pending` | `Rejected` | `SELLER` (مالك فقط) | كما أعلاه + سبب رفض إلزامي من catalog | رفض الطلب الفرعي | Update `status`, `rejection_reason` | تحرير الحجز الخاص بهذا Seller Order | علامة على استحقاق ردّ جزئي للمشتري عند اعتماد سياسة الرد (Q-06/Q-14)؛ لا رد تلقائي هنا | In-App للمشتري: رفض البائع بنداً من طلبك | `SELLER_ORDER_REJECTED` | بدون سبب = `ERR_VALIDATION`؛ فشل التحرير = Rollback |
| `Accepted` | `AwaitingPayment` | System (تلقائي) أو `SELLER`؟ — **مقترح: System** عند اكتمال قبول كل البائعين | كل Seller Orders في `Accepted` (أو نهائية مرفوضة) | تحويل Parent إلى `AwaitingPayment` وفتح مهلة الدفع | Update `parent_orders.status` + كل Seller Order مقبول إلى `AwaitingPayment` | الحجز يستمر حتى نهاية مهلة الحجز | Payment ينتظر رفع الإيصال من المشتري | In-App للمشتري: طلبك بانتظار الدفع/رفع الإيصال | `ORDER_AWAITING_PAYMENT` | إن رُفع إيصال قبل الانتقال = `ERR_STATE_CONFLICT` |
| `AwaitingPayment` | `Paid` | `FINANCIAL_ADMIN` فقط (عند Verified) — انظر PAYMENT_STATE_MACHINE | Payment في `Verified`؛ المبلغ مطابق لإجمالي Parent | اعتماد الدفع وفتح التجهيز | Update Seller Orders إلى `Paid`, Payment إلى `Verified`؛ إنشاء Ledger Entries | لا تغيير مخزون عند الدفع (التغيير عند التسليم) | تخصيص المبلغ على مستوى Parent مع سجلات لكل Seller Order (مقترح، Q-05) | In-App للمشتري والبائعين: تم تأكيد الدفع | `PAYMENT_VERIFIED` + `ORDER_PAID` | منع Double-Verify بـ Idempotency + Unique Constraint على Payment Reference |
| `Paid` | `Preparing` | `SELLER` (مالك فقط) | Seller Order في `Paid`؛ حالة البائع Approved | بدء تجهيز الشحنة | Update `status`, `preparing_at` | لا تغيير | لا تغيير | In-App للمشتري: جارٍ تجهيز طلبك | `ORDER_PREPARING` | محاولة من بائع آخر = `ERR_FORBIDDEN` عبر Authorization Check |
| `Preparing` | `ReadyForDelivery` | `SELLER` (مالك فقط) | التجهيز مكتمل؛ بيانات التسليم مكتملة | تعليم الجاهزية للتسليم | Update `status`, `ready_at` | لا تغيير (ما زال Reserved) | لا تغيير | In-App للمشتري: طلبك جاهز للتسليم | `ORDER_READY` | تسليم بيانات ناقصة = `ERR_VALIDATION` |
| `ReadyForDelivery` | `InDelivery` | `SELLER` أو `OPERATIONS_ADMIN`؟ — **مقترح: SELLER** عند بدء التسليم الفعلي (Q-15: جهة التسليم) | Seller Order في `ReadyForDelivery` | بدء التسليم وتسجيل مرجع/وسيلة التسليم إن وُجدت | Update `status`, `in_delivery_at`, `delivery_reference` (nullable) | لا تغيير | لا تغيير | In-App للمشتري: طلبك في الطريق | `ORDER_IN_DELIVERY` | فشل تسجيل = Rollback؛ إعادة المحاولة Idempotent لنفس الطلب |
| `InDelivery` | `Completed` | `BUYER` / `BUSINESS_BUYER` (تأكيد استلام) أو System عند تأكيد موثّق (Q-15) | البضائع سُلّمت فعلياً؛ المهلة/الإثبات المقترح مستوفى | إتمام الطلب الفرعي وتحويل المخزون Reserved→Sold | Update `status`, `completed_at`؛ خصم مخزون (انظر INVENTORY) | `reserved -= qty` و `sold += qty` لكل بند في نفس Transaction | استحقاق التسوية للبائع يصبح مؤهلاً (انظر SETTLEMENT_WORKFLOW) | In-App للبائع والمشتري: اكتمل الطلب | `ORDER_COMPLETED` | التأكيد المزدوج = Idempotent، لا خصم مزدوج |
| `Pending` / `Accepted` / `AwaitingPayment` | `Cancelled` | `BUYER` (قبل الدفع) أو `SELLER` أو `OPERATIONS_ADMIN` | لم يُسلَّم بعد؛ لم يُعتمد دفع نهائياً | إلغاء الطلب الفرعي | Update `status`, `cancelled_at`, `cancellation_reason` | تحرير الحجز إذا لم يُسلَّم | إن وُجد Payment غير معتمد: يُلغى/يُرفض؛ لا رد تلقائي | In-App للطرف الآخر | `ORDER_CANCELLED` | إلغاء بعد `Paid` ممنوع هنا = `ERR_STATE_CONFLICT`؛ يمر عبر Refund/Dispute |
| `Paid` / `Preparing` | `Cancelled` | `OPERATIONS_ADMIN` فقط (استثناء موثّق) | سبب قسري موثّق؛ قرار شرعي/تشغيلي (Q-14) | إلغاء استثنائي | Update `status`, `cancelled_at`, reason | تحرير الحجز إن لم يُسلَّم | فتح مسار Refund (إن اعتُمد، Q-06) | In-App للمشتري والبائع | `ORDER_CANCELLED` + `ADMIN_OVERRIDE` | بدون صلاحية = `ERR_FORBIDDEN`؛ Audit إلزامي |
| أي غير نهائي | `Disputed` | `BUYER` أو `SELLER` (طالب النزاع) أو `OPERATIONS_ADMIN` (فتحاً) | سبب نزاع موثّق + أدلة إن وُجدت | تجميد الاستحقاقات ريثما يُبتّ | Update `status=Disputed`, `dispute_reason`, `disputed_at` | الحجز يُجمَّد حسب المرحلة: قبل التسليم يُحرَّر أو يُبقى؟ **مقترح: يُبقى Reserved حتى البتّ** (Q-14) | تجميد استحقاق التسوية لهذا Seller Order | In-App للطرف الآخر + `OPERATIONS_ADMIN` | `ORDER_DISPUTED` | فتح نزاع من حالة نهائية `Completed` مسموح ضمن مهلة مقترحة (Q-14) غيرها `ERR_STATE_CONFLICT` |
| `Disputed` | `Completed` أو `Refunded` أو `Cancelled` | `OPERATIONS_ADMIN` (قرار النزاع) — و`FINANCIAL_ADMIN` لشقّ الردّ المالي | قرار موثّق بالحيثيات؛ أدلة مراجعة | تنفيذ قرار النزاع حسب نوعه | Update `status` حسب القرار + `dispute_resolution` | حسب القرار: إتمام=Reserved→Sold؛ رد/إلغاء=تحرير الحجز إن لم يُسلَّم | `Refunded` يفتح مسار ردّ (Q-06)؛ `Completed` يُبقي الاستحقاق | In-App للطرفين | `DISPUTE_RESOLVED` | غياب الحيثيات = `ERR_VALIDATION`؛ لا قرار صامت |
| `Completed` / `Paid` | `Refunded` | `FINANCIAL_ADMIN` فقط (تنفيذ مالي) + قرار منشأ قانوني حسب Q-06/Q-14 | Payment في `Verified`؛ قرار ردّ موثّق؛ لم يُردّ سابقاً لنفس المبلغ | إنشاء Refund Record وLedger عكسي متوازن | Update `status=Refunded`; Insert refund + ledger reversal | إن لم تُسلَّم البضائع: تحرير الحجز؛ إن سُلّمت: لا إعادة مخزون تلقائي (قرار نزاع، Q-14) | خصم من مستحق البائع/إثبات ردّ خارجي بالمرجع | In-App للمشتري والبائع | `REFUND_ISSUED` | منع الردّ المزدوج بـ Unique Constraint على `(payment_id, refund_reference)` |
| `Paid` | `Preparing` | انظر صف `Paid→Preparing` أعلاه | — | — | — | — | — | — | — | (تكرار مرجعي لمنع حذف السطر من مراجعات لاحقة) |

> ملاحظة: لا انتقال من Frontend مباشرة. كل انتقال أعلاه يجب أن يمر بـ API Backend يتحقق من: المصادقة، التفويض (Authorization)، الحالة الحالية، والشروط المسبقة — في Transaction واحدة مع Audit Log وOutbox للإشعارات.

## 4. قاعدة اشتقاق حالة Parent Order (PROPOSED — قرار مطلوب)

Parent Order **لا يُقبل ولا يُرفض** من البائع؛ تُقبَل/تُرفَض Seller Orders فقط. حالة Parent مشتقة حصراً:

| # | شرط Seller Orders | Parent Status المشتقة | ملاحظة |
|---|---|---|---|
| 1 | أي Seller Order في `Disputed` | `Disputed` | **PROPOSED (Q-01)** — أسبقية النزاع لمنع إظهار Parent كمكتمل والحياة نزاع مفتوح |
| 2 | الكل `Completed` | `Completed` | إجماع كامل |
| 3 | الكل في حالات نهائية (Completed/Rejected/Cancelled/Refunded) وفيها واحد على الأقل `Completed` | `Completed` مع علم `partially_fulfilled = true` | **PROPOSED (Q-02)** — اكتمال جزئي؛ يُترك للمشتري/التشغيل معالجة الأجزاء المرفوضة مالياً (ردّ جزئي) |
| 4 | الكل نهائي وكلها `Refunded` | `Refunded` | ردّ كامل |
| 5 | الكل نهائي ولا `Completed` بينها (Rejected/Cancelled/Refunded مختلطة) | `Cancelled` | **PROPOSED (Q-03)** ما لم يتفق الكل على Refunded |
| 6 | غير نهائية مختلطة: الأقل تقدّماً غير النهائي هو المرجع، إلا أن الأسبقية: `Pending` > `AwaitingPayment` > `Paid` > `Preparing` > `ReadyForDelivery` > `InDelivery` | حالة الأقل تقدّماً | مثال: واحد `Pending` وآخر `Paid` ⇒ Parent = `Pending` |
| 7 | الكل `Accepted` | `AwaitingPayment` (Parent) | Seller Orders قد تبقى `Accepted` لحين اكتمال القبول ثم تنتقل جماعةً (صف الانتقال أعلاه) |
| 8 | الكل `AwaitingPayment` | `AwaitingPayment` | — |
| 9 | Parent بلا Seller Orders | ممنوع إنشاءً (`ERR_VALIDATION`) | Checkout بلا بائع مستحيل بنيوياً |

أمثلة للتوضيح:

| Seller Orders (A,B,C) | Parent المشتقة (حسب المقترح) |
|---|---|
| Completed, Completed, Completed | `Completed` |
| Completed, Rejected, Completed | `Completed` + `partially_fulfilled=true` (Q-02) |
| Disputed, Completed, Completed | `Disputed` (Q-01) |
| Rejected, Cancelled, Rejected | `Cancelled` (Q-03) |
| Pending, Accepted, Preparing | `Pending` (الأقل تقدّماً) |
| Paid, Paid, Paid | `Paid` |

**أسئلة قرار مطلوبة:**

- **Q-01:** هل `Disputed` لأي Seller Order يجعل Parent كله `Disputed`، أم يُبقى Parent على حالته مع إشارة نزاع فرعي فقط؟
- **Q-02:** عند اكتمال جزئي (بعض Completed وبعض Rejected/Cancelled): هل Parent = `Completed` مع `partially_fulfilled`، أم حالة جديدة؟ وما معالجة الدفع عن الأجزاء المرفوضة (ردّ جزئي إلزامي؟)?
- **Q-03:** عند الكل نهائي بلا Completed ومختلط Rejected/Cancelled/Refunded: هل Parent = `Cancelled` دائماً؟ وقاعدة Refunded مقابل Cancelled عند الاختلاط؟
- **Q-14 (مرجع من جدول الانتقالات):** مدد وصلاحيات حل النزاعات وآثاره على المخزون والمال (انظر EXCEPTION_SCENARIOS: EXC-14).
- **Q-15 (مرجع):** جهة التسليم، وإثبات التسليم، وآلية تأكيد الاستلام من المشتري (انظر SETTLEMENT/INVENTORY).

> إلى حين حسم Q-01..Q-03، تُعتمد القاعدة المقترحة أعلاه كأساس تطوير Phase 1 مع تعليمها صراحة في الاختبارات (E2E-02).

## 5. مخطط الحالة (Mermaid) — Seller Order

```mermaid
stateDiagram-v2
    [*] --> Pending
    Pending --> Accepted : SELLER يقبل
    Pending --> Rejected : SELLER يرفض بسبب
    Accepted --> AwaitingPayment : System عند اكتمال القبول
    AwaitingPayment --> Paid : FINANCIAL_ADMIN يعتمد Verified
    Paid --> Preparing : SELLER يبدأ التجهيز
    Preparing --> ReadyForDelivery : SELLER
    ReadyForDelivery --> InDelivery : SELLER بدء التسليم
    InDelivery --> Completed : BUYER يؤكد الاستلام
    Pending --> Cancelled : BUYER / SELLER / OPERATIONS_ADMIN
    Accepted --> Cancelled : BUYER / SELLER / OPERATIONS_ADMIN
    AwaitingPayment --> Cancelled : BUYER / OPERATIONS_ADMIN
    Paid --> Cancelled : OPERATIONS_ADMIN استثنائي
    Preparing --> Cancelled : OPERATIONS_ADMIN استثنائي
    Pending --> Disputed : BUYER / SELLER / OPERATIONS_ADMIN
    Paid --> Disputed : BUYER / SELLER
    InDelivery --> Disputed : BUYER / SELLER
    Completed --> Disputed : داخل مهلة النزاع Q-14
    Disputed --> Completed : OPERATIONS_ADMIN قرار
    Disputed --> Refunded : قرار + FINANCIAL_ADMIN
    Disputed --> Cancelled : قرار
    Paid --> Refunded : FINANCIAL_ADMIN بقرار موثق Q-06
    Completed --> Refunded : FINANCIAL_ADMIN بقرار نزاع Q-06
    Rejected --> [*]
    Completed --> [*]
    Cancelled --> [*]
    Refunded --> [*]
```

## 6. الانتقالات غير الصالحة (Invalid Transitions)

كل انتقال غير وارد في الجدول أعلاه غير صالح ويُرفض بـ `ERR_STATE_CONFLICT` (HTTP 409) دون أي تغيير في DB، مع تسجيل محاولة في Audit عند الحاجة:

- أي انتقال من الحالات النهائية (`Rejected`, `Completed`, `Cancelled`, `Refunded`) إلى أي حالة أخرى — باستثناء `Completed → Disputed → (Completed/Refunded)` و`Completed/Paid → Refunded` بقرار موثّق.
- `Pending → Paid` مباشرة (يجب المرور بـ `Accepted` ثم `AwaitingPayment`).
- `AwaitingPayment → Preparing` (يجب `Paid` أولاً باعتماد FINANCIAL_ADMIN).
- `Pending → InDelivery` / `Accepted → Completed` / أي قفز فوق مراحل التجهيز والتسليم.
- `Paid → Completed` مباشرة (يجب Preparing → ReadyForDelivery → InDelivery).
- `Rejected → Accepted` (الرفض نهائي؛ إعادة الشراء تتطلب طلباً جديداً).
- `Cancelled → *` أي انتقال خارج.
- قبول/رفض/تجهيز Seller Order لا يملكه الفاعل (بائع آخر) — يُرفض بـ `ERR_FORBIDDEN` (403) وليس `ERR_STATE_CONFLICT`.
- أي تعديل حالة يُطلب من Frontend/Client مباشرة دون API — مرفوض بنيوياً.

## 7. قواعد عامة ملزمة

1. **API only:** لا تغيير حالة من Frontend مباشرة؛ كل انتقال = Backend Operation محقّقة من الدور والحالة والملكية.
2. **Atomicity:** انتقال الحالة + أثر المخزون (إن وُجد) + Ledger (إن وُجد) + Audit + Outbox في Transaction واحدة حيثما أمكن؛ وإلا Compensation موثّق.
3. **Idempotency:** كل أمر قابل للتكرار (Checkout, Accept, Verify Payment, Complete) يحمل `Idempotency-Key`؛ التكرار يعيد نفس النتيجة دون أثر مزدوج.
4. **Derivation:** Parent يُعاد اشتقاقه في نفس Transaction التي تغيّر Seller Order؛ ممنوع ضبط Parent يدوياً.
5. **Audit لكل انتقال:** actor, role, from_state, to_state, timestamp, reason (إن وُجد), correlation_id.

## 8. روابط

- [Inventory Workflow](INVENTORY_WORKFLOW.md) — أثر الحجز والتحرير وReserved→Sold.
- [Payment State Machine](PAYMENT_STATE_MACHINE.md) — الانتقال `AwaitingPayment → Paid` مشروط بـ Verified من FINANCIAL_ADMIN.
- [Notification Matrix](NOTIFICATION_MATRIX.md) — إشعارات كل انتقال.
- [Exception Scenarios](EXCEPTION_SCENARIOS.md) — EXC-09 (رفض البائع)، EXC-11 (إلغاء)، EXC-14 (نزاع).
