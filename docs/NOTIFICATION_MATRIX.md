# Notification Matrix — مصفوفة الإشعارات

> Phase 0 — توثيق فقط. القناة الوحيدة الملزمة في MVP: **In-App**. البريد/SMS/WhatsApp فقط "عند توفر/اعتماد مزود" (Q-16) — لا تكامل مخترع ولا أوعية افتراضية. الإرسال عبر **Transactional Outbox** داخل Transaction الحدث الأصلي، مع إعادة محاولة محدودة وIdempotency (انظر §3).
>
> مراجع الرحلات (Journeys): [Order State Machine](ORDER_STATE_MACHINE.md) · [Payment State Machine](PAYMENT_STATE_MACHINE.md) · [Seller Onboarding](SELLER_ONBOARDING_WORKFLOW.md) · [Product Moderation](PRODUCT_MODERATION_WORKFLOW.md) · [Settlement](SETTLEMENT_WORKFLOW.md)

## 1. جدول الإشعارات (~20 حدثاً)

| # | Event | Recipient Role | Trigger | Channel | Message Template (ملخص بالعربية) | Required Data | Retry Policy | Failure Handling |
|---|---|---|---|---|---|---|---|---|
| N-01 | `SELLER_REGISTERED` | `SELLER` | اكتمال التسجيل | In-App | "مرحباً بك — أكمل ملف المزرعة والمتجر لتفعيل البيع" | seller_id, الاسم | Outbox: 3 محاولات × backoff | يُسجَّل الفشل؛ لا يحجب التسجيل (EXC-15) |
| N-02 | `SELLER_APPROVED` | `SELLER` | اعتماد OPS | In-App | "تم اعتماد حساب البائع — يمكنك إنشاء المنتجات" | seller_id, store_name | 3 × backoff | لا أثر على التفعيل؛ إشعار لاحق عند الاسترداد |
| N-03 | `SELLER_REJECTED` | `SELLER` | رفض OPS بسبب | In-App | "تعذّر اعتماد ملفك بسبب: {reason} — صحّح وأعد الإرسال" | reason_code, note | 3 × backoff | يبقى القرار في الملف مهما فشل الإشعار |
| N-04 | `SELLER_SUBMITTED` | `OPERATIONS_ADMIN` | إرسال للتحقق | In-App | "بائع جديد بانتظار المراجعة: {store_name}" | seller_id, store_name | 3 × backoff | قائمة الانتظار مرجع الحقيقة لا الإشعار |
| N-05 | `PRODUCT_REJECTED` | `SELLER` | رفض اعتدال منتج | In-App | "رُفض منتج «{name}»: {reason} — عدّل وأعد الإرسال" | product_id, reason | 3 × backoff | المنتج يبقى Rejected في DB |
| N-06 | `PRODUCT_APPROVED` | `SELLER` | اعتماد منتج | In-App | "اعتُمد منتج «{name}» — يمكنك نشره" | product_id, name | 3 × backoff | الحالة محفوظة؛ الرابط في لوحة البائع |
| N-07 | `ORDER_CREATED` | `BUYER`/`BUSINESS_BUYER` + كل `SELLER` معني | إنشاء Parent + Seller Orders | In-App | للمشتري: "استلمنا طلبك #{parent}"; للبائع: "طلب جديد #{seller_order} بانتظار القبول" | parent_id, seller_order_id, إجمالي | 3 × backoff | الطلب قائم؛ عدم وصول الإشعار لا يلغي الحجز |
| N-08 | `SELLER_ORDER_ACCEPTED` | `BUYER` | قبول بائع فرعي | In-App | "قَبِل {بائع} بندك من الطلب #{parent}" | seller name, parent_id | 3 × backoff | — |
| N-09 | `SELLER_ORDER_REJECTED` | `BUYER` | رفض بائع فرعي | In-App | "اعتذر {بائع} عن طلب #{parent}: {reason}" | reason, parent_id | 3 × backoff | الحجز حُرّر في DB بغض النظر |
| N-10 | `ORDER_AWAITING_PAYMENT` | `BUYER` | اكتمال القبول → AwaitingPayment | In-App | "طلبك بانتظار دفع الإيصال — ارفع الإيصال للاعتماد" | parent_id, amount_total, deadline (Q-04) | 3 × backoff | المهلة يعرضها النظام من DB لا من الإشعار |
| N-11 | `PAYMENT_RECEIPT_RECEIVED` | `FINANCIAL_ADMIN` | رفع إيصال (PendingVerification) | In-App | "إيصال جديد بانتظار المراجعة للطلب #{parent}" | payment_id, amount | 3 × backoff | قائمة الانتظار مرجع الحقيقة |
| N-12 | `PAYMENT_VERIFIED` | `BUYER` + كل `SELLER` | اعتماد FINANCIAL_ADMIN | In-App | "تأكدنا من دفع طلبك #{parent} — بدأ التجهيز" | parent_id, amount | 3 × backoff | Order Paid في DB أولاً |
| N-13 | `PAYMENT_REJECTED` | `BUYER` | رفض إيصال بسبب | In-App | "لم نتمكن من اعتماد إيصالك: {reason} — صحّح وأعد الرفع" | reason_code, note | 3 × backoff | الحالة Rejected تبقى؛ إعادة الرفع متاحة |
| N-14 | `ORDER_PAID`/`PREPARING` | الطرف الآخر (مشتري↔بائع) | Seller Order → Preparing | In-App | "جارٍ تجهيز طلبك #{seller_order}" | seller_order_id | 3 × backoff | — |
| N-15 | `ORDER_READY` | `BUYER` | → ReadyForDelivery | In-App | "طلبك جاهز للتسليم #{seller_order}" | seller_order_id, seller | 3 × backoff | — |
| N-16 | `ORDER_IN_DELIVERY` | `BUYER` | → InDelivery | In-App | "طلبك خرج للتسليم #{seller_order}" | delivery_reference (إن وُجد) | 3 × backoff | — |
| N-17 | `ORDER_COMPLETED` | `SELLER` + `BUYER` | تأكيد استلام | In-App | "اكتمل طلبك #{seller_order} — شكراً لك" | seller_order_id | 3 × backoff | المخزون/التسوية في DB أولاً |
| N-18 | `ORDER_CANCELLED` | الطرف الآخر + OPS عند الاستثناء | أي إلغاء | In-App | "أُلغي الطلب #{seller_order}: {reason}" | reason | 3 × backoff | تحرير الحجز قبل/مع الإشعار |
| N-19 | `ORDER_DISPUTED` / `DISPUTE_RESOLVED` | الطرفان + `OPERATIONS_ADMIN` | فتح/حسم نزاع | In-App | "فُتح نزاع على الطلب #{seller_order} — قيد المراجعة" / "حُسم النزاع: {outcome}" | dispute_id, reason/outcome | 3 × backoff | تجميد الاستحقاقات في DB أولاً |
| N-20 | `RESERVATION_EXPIRING` / `EXPIRED` | `BUYER` | قرب/وقوع انتهاء الحجز | In-App | "حجزك سينتهي قريباً — أكمل الدفع" / "انتهى حجز الطلب #{parent}" | expires_at, parent_id | 3 × backoff | الانتهاء الفعلي Job في DB (INVENTORY S4) |
| N-21 | `SETTLEMENT_REQUESTED` | `FINANCIAL_ADMIN` | طلب بائع جديد | In-App | "طلب تسوية جديد من {بائع} بمبلغ {net}" | settlement_id, seller | 3 × backoff | الطلب في DB مرجع الحقيقة |
| N-22 | `SETTLEMENT_APPROVED` | `SELLER` | اعتماد مالي | In-App | "اعتُمدت تسويتك بمبلغ {net} — جارٍ التحويل" | settlement_id, amount, method | 3 × backoff | — |
| N-23 | `SETTLEMENT_REJECTED` | `SELLER` | رفض مالي بسبب | In-App | "رُفضت التسوية: {reason} — راجع التفاصيل" | reason | 3 × backoff | التجميد حُرّر في DB |
| N-24 | `SETTLEMENT_COMPLETED` | `SELLER` | إغلاق بمرجع تحويل | In-App | "تم تحويل مستحقاتك {amount} بمرجع {transfer_reference}" | transfer_reference, method, amount | 3 × backoff | الإغلاق في DB أولاً |
| N-25 | `REFUND_ISSUED` | `BUYER` + `SELLER` | تنفيذ ردّ موثّق | In-App | "تم رد مبلغ {amount} للطلب #{parent} بمرجع {refund_reference}" | refund_reference, amount | 3 × backoff | القيد العكسي في DB أولاً |

## 2. القنوات (Channels)

| القناة | الحالة | شرط التفعيل |
|---|---|---|
| In-App (داخل المنصة) | **MVP ملزمة** | قائمة إشعارات مرتبطة بالمستخدم/الدور |
| Email | عند توفر/اعتماد مزود (Q-16) | اعتماد مزود + قوالب + نطاق؛ لا يُفترض وجوده |
| SMS | عند توفر/اعتماد مزود (Q-16) | اعتماد مزود + سياسة تكلفة/حدود |
| WhatsApp | عند توفر/اعتماد مزود (Q-16) | اعتماد مزود رسمي + قوالب موافق عليها |

لا يُرسل أي إشعار خارجي في Phase 0/1 الأولي قبل اعتماد المزود صراحةً (Q-16)؛ يُبنى الـ Outbox بحيث تُضاف قناة دون تغيير منطق الأحداث.

## 3. سياسة إعادة المحاولة والـ Outbox

- **Transactional Outbox:** يُكتب سجل الإشعار في نفس Transaction حدث الحالة؛ Worker منفصل يقرأ ويرسل. سقوط الـ Worker لا يفقد الحدث.
- **Bounded retry:** حدّ أقصى مقترح **3 محاولات** بتراجع أُسّي (مقترح تشغيلي، يُضبط Phase 1) ثم Dead-Letter تُنبّه التشغيل (`OPERATIONS_ADMIN`/`PLATFORM_ADMIN`).
- **Idempotent delivery:** كل إشعار بمفتاح فريد `event_id`؛ المزود/المستهلك يمنع التكرار الظاهر للمستخدم (In-App: صف فريد per recipient+event).
- فشل الإرسال أبداً لا يعكس حدث العمل الأصلي (الطلب/الدفع/التسوية تبقى كما هي في DB) — انظر EXC-15.

## 4. البيانات المطلوبة في كل إشعار (Required Data)

`recipient_user_id/role`, `event_code`, `entity_type+id` (parent/seller_order/payment/product/seller/settlement), `template_ar`, `params` (أسماء/مبالغ/أسباب تُعبأ من الـ DB لحظة الإنشاء لا من العميل), `correlation_id`, `created_at`, `channel`, `status` (Pending/Sent/DeadLetter), `attempts`, إلزاماً لا بيانات حساسة زائدة (لا مرجع إيصال كامل للبائع، لا بيانات دفع).

## 5. أسئلة قرار مفتوحة

- **Q-16:** اعتماد مزودات Email/SMS/WhatsApp ونطاق كل منها وقوالبها وحدود الإرسال.
- **Q-04:** نص/توقيت إشعار انتهاء الحجز (يعتمد مهلة الحجز المعتمدة).
- حدود تردد الإشعارات (تجميع أحداث الطلب الفرعية المتلاحقة) — قرار تجربة مستخدم Phase 1.
