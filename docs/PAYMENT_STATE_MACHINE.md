# Payment State Machine — آلة حالات الدفع

> Phase 0 — توثيق فقط، لا كود، ولا بوابة دفع. نموذج العمل المقترح: **إيصال يرفعه المشتري (Receipt Upload) ويراجعه FINANCIAL_ADMIN** — الرفع لا يعني التأكيد. لا بيانات بطاقات، لا بوابة دفع غير معتمدة، لا ادعاء Escrow.
>
> الأدوار: `BUYER` / `BUSINESS_BUYER` يرفعان؛ `FINANCIAL_ADMIN` فقط يراجع ويعتمد/يرفض.
>
> مرتبطة بـ: [Order State Machine](ORDER_STATE_MACHINE.md) · [Settlement Workflow](SETTLEMENT_WORKFLOW.md) · [Inventory Workflow](INVENTORY_WORKFLOW.md)

## 1. حالات الدفع (Payment States)

| الحالة | المعنى | ملاحظة |
|---|---|---|
| `Initiated` | أُنشئ سجل دفع مرتبط بـ Parent Order بانتظار رفع الإيصال | يُنشأ تلقائياً مع Checkout |
| `PendingVerification` | رفع المشتري الإيصال ومستوفٍ للبيانات، بانتظار مراجعة FINANCIAL_ADMIN | الرفع ≠ تأكيد |
| `Verified` | اعتمد FINANCIAL_ADMIN الإيصال؛ يُبنى Ledger متوازن ويتقدم Seller Orders إلى `Paid` | نهائية مالياً (الرد يكون بسجل جديد) |
| `Failed` | فشلت محاولة/رفع (بيانات خاطئة تقنياً، ملف تالف، مبلغ غير مطابق عند الرفع) | قد يسمح بإعادة رفع حسب السبب |
| `Rejected` | رفض FINANCIAL_ADMIN الإيصال بعد مراجعة بشرية بسبب موثّق | المشتري يعيد الرفع (Resubmit) — انظر §5 |
| `Expired` | انتهت مهلة رفع/إعادة الرفع المقترحة (Q-04 لمهلة الحجز مرتبطة) دون اعتماد | يُحرَّر الحجز حسب Inventory — Q مفتوح للمدة |
| `Refunded` | تم تنفيذ ردّ كامل لمبلغ معتمد سابقاً بسجل ردّ مستقل ومرجع خارجي | يتطلب قراراً (Q-06/Q-14)؛ لا حذف للسجل الأصلي |
| `PartiallyRefunded` | **عند اعتمادها فقط — FUTURE/OPTIONAL (Q-06)** | لا تُفعَّل في MVP ما لم تُعتمد صراحة؛ تُوثَّق هنا للتصميم المستقبلي فقط |

## 2. مخطط الحالة (Mermaid)

```mermaid
stateDiagram-v2
    [*] --> Initiated : Checkout ينشئ Payment
    Initiated --> PendingVerification : BUYER يرفع الإيصال
    Initiated --> Expired : انتهاء مهلة الرفع Q-04
    PendingVerification --> Verified : FINANCIAL_ADMIN يعتمد
    PendingVerification --> Rejected : FINANCIAL_ADMIN يرفض بسبب
    PendingVerification --> Failed : تحقق آلي/ملف فاشل
    Rejected --> PendingVerification : BUYER إعادة رفع Resubmit
    Failed --> PendingVerification : BUYER إعادة رفع
    Failed --> Expired : نفاد المحاولات Q-07
    Verified --> Refunded : رد كامل بقرار FINANCIAL_ADMIN Q-06
    Verified --> PartiallyRefunded : مستقبل/اختياري عند اعتمادها Q-06
    PartiallyRefunded --> Refunded : استكمال الرد حتى الكل
    Expired --> [*]
    Refunded --> [*]
    Verified --> [*] : ما لم يطلب رد موثق
```

## 3. من يرفع ومن يعتمد — جدول الأدوار

| الإجراء | الفاعل | الحالات المسموحة | ملاحظة |
|---|---|---|---|
| إنشاء Payment (`Initiated`) | System تلقائياً عند Checkout | Parent في `Pending`/`AwaitingPayment` | مبلغ = إجمالي Parent snapshot |
| رفع الإيصال + البيانات | `BUYER` أو `BUSINESS_BUYER` مالك Parent فقط | `Initiated`, `Rejected`, `Failed` | أي مستخدم آخر = `ERR_FORBIDDEN` |
| إعادة الرفع بعد رفض/فشل | نفس المشتري المالك | `Rejected`, `Failed` | سجل محاولة جديد (Payment Attempt) لا تعديل صامت للسجل المرفوض |
| مراجعة واعتماد (`Verified`) | **`FINANCIAL_ADMIN` فقط** | `PendingVerification` | لا `SELLER` ولا `OPERATIONS_ADMIN` ولا `PLATFORM_ADMIN` وحده ما لم يُمنح دور مالي صراحة (Separation of Duties) |
| رفض (`Rejected`) + سبب | `FINANCIAL_ADMIN` فقط | `PendingVerification` | سبب إلزامي من Catalog (§6) |
| تنفيذ ردّ (`Refunded`) | `FINANCIAL_ADMIN` + قرار موثّق (Q-06/Q-14) | `Verified` | سجل ردّ مستقل؛ لا عكس صامت |
| الاطلاع على حالة الدفع | مالك Parent، بائعو Seller Orders التابعون (محدود: حالة دفع طلبهم الفرعي)، `FINANCIAL_ADMIN`, `OPERATIONS_ADMIN` (للتشغيل) | — | البائع لا يرى إيصال المشتري الكامل إلا بقدر الحاجة — مقترح أمان |

## 4. البيانات المطلوبة لرفع الإيصال

| الحقل | إلزامي؟ | التحقق المقترح |
|---|---|---|
| `amount` (المبلغ المدفوع) | نعم | يجب أن يساوي إجمالي Parent snapshot؛ الاختلاف = `ERR_AMOUNT_MISMATCH` مع إتاحة رفع تصحيحي |
| `method` (وسيلة الدفع المعلنة) | نعم | قيم من Catalog معتمدة تشغيلياً (تحويل بنكي، إيداع نقدي، COD عند اعتمادها Q-07) — **لا قيم مخترعة كحقائق بوابة** |
| `reference` (مرجع العملية/التحويل) | نعم | فريد على مستوى النظام (Unique) لمنع التكرار؛ انظر §7 |
| `receipt_file` (ملف الإيصال) | نعم | نوع/حجم مقبول؛ يُخزَّن بأمان؛ لا يُعرض إلا لـ FINANCIAL_ADMIN ومالك الدفع |
| `date` (تاريخ/وقت الدفع المعلن) | نعم | لا يكون في المستقبل؛ ضمن نافذة معقولة من إنشاء الطلب (Q مفتوح للمدة) |
| ملاحظات المشتري | اختياري | نصية محدودة الطول |

لا يُطلب ولا يُخزَّن مطلقاً: رقم بطاقة، CVV، بيانات اعتماد بنكية. أي حقل من هذا القبيل = رفض عند الـ API (`ERR_VALIDATION`).

## 5. تدفق الرفض وإعادة الرفع (Reject + Resubmit)

1. FINANCIAL_ADMIN يراجع `PendingVerification` فيرفض بسبب من §6 + ملاحظة للمشتري.
2. الحالة = `Rejected`؛ يبقى Parent في `AwaitingPayment` (لا يتقدم ولا يلغى تلقائياً)؛ الحجز يستمر حتى مهلة الحجز (Q-04).
3. المشتري يعيد الرفع: يُنشأ Payment Attempt جديد بـ `PendingVerification` ويرتبط بسجل الرفض السابق (سلسلة محاولات كاملة في Audit).
4. حدّ مقترح للمحاولات/المهلة قبل `Expired` — **Q-07 (عدد المحاولات ومهلة إعادة الرفع)**.
5. لا يُسمح بمحاولتين `PendingVerification` متوازيتين لنفس Payment (قفل/شرط حالة على آخر Attempt).

## 6. أسباب الرفض (Proposed Catalog)

| Code | السبب | قابلية التصحيح |
|---|---|---|
| `RECEIPT_UNREADABLE` | الإيصال غير مقروء/ناقص | إعادة رفع أوضح |
| `AMOUNT_MISMATCH` | المبلغ لا يطابق إجمالي Parent | رفع بالمبلغ الصحيح |
| `REFERENCE_INVALID` | المرجع غير صحيح/لا يُطابق الإيصال | تصحيح المرجع |
| `REFERENCE_DUPLICATE` | المرجع مستخدم سابقاً | تحقيق مالي قبل أي اعتماد جديد (§7) |
| `DATE_OUT_OF_RANGE` | تاريخ خارج النطاق المقبول | تصحيح/توضيح |
| `METHOD_NOT_ACCEPTED` | الوسيلة المعلنة غير مقبولة تشغيلياً | وسيلة معتمدة (Q-07) |
| `OTHER` + نص إلزامي | سبب آخر موثّق | حسب الملاحظة |

## 7. منع التكرار (Duplicate Prevention)

| الآلية | التطبيق |
|---|---|
| Idempotency-Key على الرفع | نفس المفتاح + نفس الطلب ⇒ إعادة نفس Attempt دون إنشاء مزدوج؛ مفتاح مختلف + محتوى متماثل يمر للتحقق التالي |
| Unique Payment Reference | قيد فريد على `(reference)` عبر كل Payments المعتمدة/قيد المراجعة (حسب نطاق يُحسم بـ Q: كل المراجع أم Verified فقط — مقترح: كل غير المرفوضة نهائياً) |
| فحص حالة | الرفع مسموح فقط من `Initiated/Rejected/Failed`؛ أي محاولة من `PendingVerification/Verified` = `ERR_STATE_CONFLICT` |
| منع الاعتماد المزدوج | اعتماد Verified واحد لكل Payment (قيد حالة + Transaction + Lock على صف Payment) |
| منع الرد المزدوج | قيد فريد على `(payment_id, refund_reference)` |

## 8. الارتباط بـ Parent Order وتخصيص المبلغ (Allocation) — PROPOSED (Q-05)

- **مقترح معتمد للتصميم:** دفع واحد (Payment) على مستوى Parent Order يغطي الإجمالي؛ عند `Verified` يُخصَّص المبلغ بدفترياً على Seller Sub-Orders.
- القيود المقترحة:
  - `Σ allocations لجميع Seller Orders = إجمالي Parent المدفوع` (Verified amount).
  - كل Seller Order له Allocation Record خاص به (المبلغ الإجمالي الفرعي، ولاحقاً: العمولة المستقطعة، والصافي المستحق — انظر SETTLEMENT_WORKFLOW).
  - رفض Seller Order لاحقاً لبند ضمن Parent مدفوع ⇒ استحقاق ردّ جزئي لذلك الـ Allocation فقط (يستلزم اعتماد Partial Refund، Q-06)؛ إلى ذلك يُجمَّد المبلغ ويُبتّ عبر Dispute/Operations (EXC-09).
- **Q-05:** اعتماد نموذج (دفع واحد على Parent + Ledger فرعي لكل بائع) مقابل دفع منفصل لكل Seller Order؟ المقترح أعلاه هو دفع واحد على Parent.
- **Q-06:** اعتماد `PartiallyRefunded` وسياستها (من يقرر، مدد، مبالغ دنيا) — إلى حينه لا ردّ جزئي آلي.
- **Q-07:** اعتماد بديل COD (الدفع نقداً عند الاستلام) أو إيصال مباشر بوسائل محددة، وحدّ المحاولات ومهلة الرفع (Expired).

## 9. Ledger عند Verified (Balanced Double Entry — مقترح)

عند انتقال Payment إلى `Verified` فقط (لا عند الرفع) تُنشأ قيود دفترية متوازنة (مجموع المدين = مجموع الدائن) لكل تخصيص:

| القيد | مدين (Dr) | دائن (Cr) | المبلغ |
|---|---|---|---|
| استلام مقابل | `CLEARING_RECEIPTS` (مقاصة إيصالات قيد المطابقة) | `PARENT_ORDER_PAYABLE` (التزام للطلب/البائعين) | إجمالي Parent |
| تخصيص لكل Seller Order | `PARENT_ORDER_PAYABLE` | `SELLER_PAYABLE:{seller_id}` (إجمالي مستحق البائع قبل العمولة) | إجمالي Seller Order الفرعي |
| عند إتمام Seller Order (لاحقاً، عند التسوية — انظر Settlement) | `SELLER_PAYABLE:{seller_id}` | `COMMISSION_INCOME` + `SELLER_PAYABLE_NET:{seller_id}` (صافي التسوية) | العمولة/الصافي حسب نسبة معتمدة (Q-08) |

- لا قيد عند الرفع (`PendingVerification`) — الحجز محاسبي فقط في Attempt Log لا Ledger.
- أي ردّ لاحق = قيود عكسية متوازنة جديدة بمرجع الرد، لا حذف/تعديل للقيود الأصلية.
- **Q-08:** نسبة العمولة وأساسها (نسبة من الإجمالي؟ من الصافي؟ لكل فئة؟) — قرار مالي مطلوب؛ لا رقم افتراضي هنا.

## 10. قواعد صارمة (Rules)

1. **Upload ≠ Confirmation:** رفع الإيصال لا يعني دفعاً مؤكداً؛ لا تقدم طلب ولا استحقاق بائع قبل `Verified` من FINANCIAL_ADMIN.
2. **No card data:** لا جمع/حفظ لبيانات بطاقات إطلاقاً.
3. **No unapproved gateway:** لا تكامل بوابة دفع قبل اعتماد صريح (مزود، تعاقد، نطاق) — يُوثَّق بقرار لاحق فقط.
4. **No escrow claim:** لا ادعاء احتجاز ضمان (Escrow) في أي نص للمستخدم أو مستند؛ النموذج مقاصة/مستحقات دفترية لحين قرار مخالف موثّق.
5. اعتماد FINANCIAL_ADMIN وحده؛ فصل مهام (SoD) عن البائع والمشتري والمشغّل.

## 11. فشل ومعالجة (Failure Handling)

| السيناريو | الاستجابة |
|---|---|
| ملف مرفوض (نوع/حجم) | `ERR_FILE_INVALID` دون تغيير حالة |
| مرجع مكرر | `ERR_DUPLICATE_REFERENCE`؛ لا إنشاء Attempt جديد |
| مبلغ غير مطابق عند الرفع | `ERR_AMOUNT_MISMATCH`؛ تبقى الحالة؛ يمكن التصحيح |
| اعتماد متزامن لمحاولتين | Lock على Payment؛ الثاني = `ERR_STATE_CONFLICT` |
| انتهاء المهلة | `Expired` + تحرير الحجز حسب INVENTORY_WORKFLOW حسب القرار (Q-04/Q-07) |
| انقطاع اتصال أثناء الرفع | Idempotency-Key يعيد نفس Attempt عند إعادة المحاولة (EXC-16) |

## 12. أسئلة قرار مفتوحة

- Q-04: مدة الحجز ومهلة رفع/إعادة رفع الإيصال قبل Expired.
- Q-05: نموذج التخصيص (دفع Parent واحد + Ledger فرعي) مقابل دفع منفصل.
- Q-06: اعتماد PartiallyRefunded وسياسة الرد الكلي/الجزئي.
- Q-07: اعتماد COD/وسائل محددة، وحد محاولات الرفع، ونطاق فريد المرجع.
- Q-08: العمولة (نسبة وأساس) وتوقيت إثباتها.
- Q-14: قرارات النزاع/الرد وصلاحياتها ومددها القانونية/التشغيلية.
