# Exception Scenarios — سيناريوهات الاستثناء ومعالجتها

> Phase 0 — توثيق فقط. نمط رمز الخطأ موحّد: `ERR_*` مع HTTP مناسب (400 Validation / 401 Auth / 403 Forbidden / 404 / 409 Conflict / 422 Unprocessable / 500). رسالة المستخدم بالعربية ودية دون كشف تفاصيل داخلية. كل استثناء يُقترن بـ Audit + Test Scenario قابل للتحقق في E2E (انظر [E2E Test Scenarios](E2E_TEST_SCENARIOS.md)).
>
> مرتبطة: [Order](ORDER_STATE_MACHINE.md) · [Payment](PAYMENT_STATE_MACHINE.md) · [Inventory](INVENTORY_WORKFLOW.md) · [Notifications](NOTIFICATION_MATRIX.md)

## جدول الاستثناءات EXC-01 .. EXC-16

| ID | Scenario | Trigger | Expected Behavior | Backend Response | User Message (AR) | Recovery | Audit | Test Scenario |
|---|---|---|---|---|---|---|---|---|
| EXC-01 | Registration Fail (فشل التسجيل) | بريد/جوال مكرر أو بيانات ناقصة عند تسجيل BUYER/SELLER | لا إنشاء حساب جزئي؛ قائمة أخطاء حقلية | `ERR_VALIDATION` (400) أو `ERR_DUPLICATE` (409) | "تعذّر إنشاء الحساب — تحقق من البيانات وحاول مجدداً" | تصحيح الحقول وإعادة الإرسال؛ جاهز لاستعادة وصول إن كان الحساب موجوداً | `AUTH_REGISTER_FAILED` (reason) | E2E-01 خطوة مسبقة + اختبار API مخصص |
| EXC-02 | Login Fail (فشل تسجيل الدخول) | بيانات اعتماد خاطئة أو حساب معطّل/مجمّد | جلسة غير منشأة؛ رسالة عامة دون إفصاح | `ERR_UNAUTHORIZED` (401) | "بيانات الدخول غير صحيحة — حاول مجدداً" | إعادة محاولة؛ إعادة تعيين كلمة المرور عند اعتمادها | `AUTH_LOGIN_FAILED` | E2E-07/G (رفض وصول غير مصرح) |
| EXC-03 | Product Unavailable (منتج غير متاح) | منتج كان في السلة ثم أصبح Hidden/Suspended/محذوف منطقياً عند Checkout | Checkout يُرفض للبند المعني دون حجز أي بند آخر (Rollback) | `ERR_PRODUCT_UNAVAILABLE` (409) | "أحد المنتجات لم يعد متاحاً — راجع سلتك" | إزالة البند من السلة وإعادة Checkout | `CHECKOUT_BLOCKED_UNAVAILABLE` | E2E-01 (سكريناريو فرعي) |
| EXC-04 | Price Changed (تغيّر السعر) | سعر المنتج تغيّر بين الإضافة للسلة وCheckout | يُعرض السعر الجديد ويُطلب تأكيد صريح قبل الحجز؛ لا سعر صامت مختلف | `ERR_PRICE_CHANGED` (409) مع `new_price` | "تغيّر سعر «{name}» إلى {new_price} — راجع وأكّد" | تأكيد السعر الجديد فيُعاد Snapshot؛ أو إزالة البند | `PRICE_CHANGED_AT_CHECKOUT` | E2E-01 (فرعي) |
| EXC-05 | Out of Stock (نفاد المخزون) | طلب كمية > `stock_available` عند Checkout | لا حجز؛ بيان البند والمتاح | `ERR_OUT_OF_STOCK` (409) | "الكمية المطلوبة من «{name}» غير متوفرة حالياً" | تقليل الكمية أو إزالة البند ثم إعادة المحاولة | `CHECKOUT_OUT_OF_STOCK` | E2E-04 (D) |
| EXC-06 | Double-Click Purchase (نقر مزدوج عند الشراء) | إرسالان متزامنان لنفس Checkout (مشتري واحد) | إنشاء Parent واحد فقط عبر Idempotency-Key + قفل؛ الثاني يعيد نفس النتيجة | النجاح المكرر: `200` بنفس `parent_id` | "تم إنشاء طلبك #{parent}" (مرة واحدة ظاهرة) | تحديث/فتح الطلب الموجود؛ لا طلب ثانٍ | `ORDER_CREATED` واحد + `DUPLICATE_SUPPRESSED` | E2E-01 + E2E-04 |
| EXC-07 | Payment Fail (فشل الدفع) | رفع فاشل تقنياً (ملف تالف) أو انتهاء مهلة قبل الاعتماد | تبقى الحالة `Failed`/`Expired`؛ الحجز يُحرَّر عند Terminal (مقترح INVENTORY S5) | `ERR_FILE_INVALID` (422) أو `ERR_PAYMENT_EXPIRED` (409) | "تعذّر قبول الدفع حالياً — أعد المحاولة أو ارفع إيصالاً جديداً" | إعادة رفع صالحة خلال المهلة؛ بعد الانتهاء يُعاد الشراء | `PAYMENT_FAILED`/`PAYMENT_EXPIRED` | E2E-05 (E) |
| EXC-08 | Invalid Receipt (إيصال غير صالح) | مبلغ/مرجع/تاريخ غير مطابق + مراجعة FINANCIAL_ADMIN ترفض | الحالة `Rejected` بسبب §6 من PAYMENT؛ الحجز يستمر لمهلة إعادة الرفع (مقترح) | `ERR_RECEIPT_REJECTED` (422) + سبب | "لم نعتمد إيصالك بسبب: {reason} — صحّح وأعد الرفع" | Resubmit بإيصال مصحح (E2E-05) | `PAYMENT_REJECTED` | E2E-05 (E reject path) |
| EXC-09 | Seller Reject (رفض البائع) | Seller Order في `Pending` يرفض بسبب | تحرير حجز الفرعي فقط؛ Parent يُشتق من جديد؛ المشتري يُبلَّغ | `200` (رفض ناجح) — والشق الخاطئ: `ERR_VALIDATION` إن غاب السبب | للبائع: "رُفض الطلب الفرعي"; للمشتري: "اعتذر {بائع}: {reason}" | المشتري يستمر بالباقي/يلغي Parent؛ ردّ جزئي عند اعتماد Q-06 | `SELLER_ORDER_REJECTED` | E2E-03 (C) + E2E-02 (B) |
| EXC-10 | Reservation Expiry (انتهاء الحجز) | مرور `expires_at` قبل اكتمال مسار يحفظ الحجز | Job يحرّر الحجز Idempotently ويُلغي الطلبات المرتبطة غير المدفوعة/غير الممددة (INVENTORY S4) | (داخلي) `RESERVATION_EXPIRED`؛ للمستخدم: الطلب ملغي بسبب الانتهاء | "انتهت مهلة حجز طلبك — أعد الشراء عند توفر الكمية" | إعادة شراء جديدة إن توفرت الكمية | `RESERVATION_EXPIRED` | E2E-09 (I) |
| EXC-11 | Order Cancel (إلغاء الطلب) | إلغاء المشتري/البائع/OPS ضمن الشروط (ORDER جدول الانتقال) | تحرير الحجز إن لم يُسلَّم؛ انتقالات Parent تُشتق؛ لا إلغاء تعسفي بعد Paid إلا OPS باستثناء | `200` أو `ERR_STATE_CONFLICT` (409) إن كان ممنوعاً | "أُلغي طلبك #{id} — أُعيدت الكمية للمخزون" | إعادة شراء كطلب جديد | `ORDER_CANCELLED` | E2E-03 (C) فرعي |
| EXC-12 | Delivery Fail (فشل التسليم) | تعذر التسليم بعد `InDelivery` (رفض استلام/عنوان خاطئ/ضياع) | يُفتح مسار استثنائي: محاولة إعادة جدولة أو تحويل إلى Dispute — **آلية/أدلة التسليم: Q-15**؛ لا `Completed` صامت | `ERR_DELIVERY_FAILED` (422) عند الإبلاغ | "تعذّر تسليم طلبك — تواصل مع الدعم لاتخاذ إجراء" | إعادة محاولة تسليم أو قرار OPS/نزاع (EXC-14) | `DELIVERY_FAILED` | E2E-03 (C) فرعي بقرار Q-15 |
| EXC-13 | Settlement Mismatch (عدم مطابقة التسوية) | مجموع طلبات التسوية/مرجع تحويل لا يطابق Ledger أو مكرر | رفض المراجعة المالية أو إيقاف إغلاق `Completed`؛ فتح تحقيق مطابقة | `ERR_SETTLEMENT_MISMATCH` (422) / `ERR_DUPLICATE_REFERENCE` (409) | للبائع: "تسويتك قيد التحقق من المطابقة" | تصحيح/قيد تسوية جديد؛ مراجعة FINANCIAL_ADMIN (SETTLEMENT §6) | `SETTLEMENT_MISMATCH` | E2E-06 (F) |
| EXC-14 | Dispute (نزاع) | شكوى مشتري/بائع (جودة، عدم تسليم، مبلغ) ضمن قواعد ORDER | تجميد استحقاق الفرعي؛ Parent يصبح Disputed (مقترح Q-01)؛ بتّ OPS وFINANCIAL_ADMIN للشق المالي | `ERR_VALIDATION` إن غاب السبب؛ فتح ناجح `200` | "فُتح نزاع على طلبك — سنراجع ونعلمك بالنتيجة" | قرار موثّق: إتمام/رد/إلغاء (مدد Q-14) | `ORDER_DISPUTED`, `DISPUTE_RESOLVED` | E2E إضافي عند اعتماد Q-14 |
| EXC-15 | Notification Send Fail (فشل الإرسال) | سقوط Worker/قناة خارجية عند إرسال In-App أو مستقبلية | الحدث الأصلي في DB لا يتأثر؛ Outbox يعيد بحدّ 3 ثم Dead-Letter وتنبيه OPS | داخلي — لا خطأ للمستخدم الفاعل للحدث | (لا رسالة فورية؛ قد يصل الإشعار متأخراً) | إعادة معالجة Dead-Letter يدوياً/تلقائياً (NOTIFICATION §3) | `NOTIFICATION_DEAD_LETTER` | اختبار Outbox في Phase 1 (لا E2E مستخدم ظاهري) |
| EXC-16 | Connection Drop Mid-Operation (انقطاع أثناء عملية) | عميل ينقطع أثناء Checkout/رفع إيصال/قبول بائع | Transaction إما اكتملت كلياً أو رُدّت كلياً؛ إعادة بـ Idempotency-Key تُرجع نفس النتيجة أو تكشف عدم التنفيذ | `ERR_NETWORK` (Client) أو `200` بالتكرار الآمن | "انقطع الاتصال — أعد المحاولة وستصلك حالة طلبك" | Retry بنفس المفتاح؛ جلب الحالة الحالية للطلب | `OPERATION_RETRIED_IDEMPOTENT` | E2E-04 (D) + اختبار انقطاع Phase 1 |

## قواعد عرض موحدة

1. رسالة المستخدم (AR) عامة مهذبة؛ التفاصيل التقنية (SQL, stacks, IDs الداخلية) لا تُعرض أبداً.
2. كل `ERR_*` يحمل `correlation_id` يُسجَّل في الـ Audit ويساعد الدعم على التتبع دون كشف داخلي.
3. لا تغيير حالة جزئي عند أي خطأ: إما Transaction كاملة أو لا شيء (مع الاستثناء المقصود: Dead-Letter للإشعارات لا يمسّ حدث العمل).

## أسئلة قرار مرتبطة

- Q-04 هل المهلة قبل Expired تؤثر في EXC-07/EXC-10 (مستخدمة أعلاه كمقترح).
- Q-06 سياسة الرد في EXC-09/EXC-14.
- Q-14 صلاحيات ومدد النزاع في EXC-12/EXC-14.
- Q-15 آلية فشل/إثبات التسليم في EXC-12.
