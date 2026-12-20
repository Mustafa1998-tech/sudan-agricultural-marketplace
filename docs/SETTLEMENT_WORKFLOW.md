# Settlement Workflow — تسوية مستحقات البائعين

> Phase 0 — توثيق فقط. التسوية تحويل خارجي مسجَّل بمرجع ووسيلة؛ **لا Escrow** ولا افتراض بوابة دفع. المالية (`FINANCIAL_ADMIN`) تراجع وتعتمد، والبائع يطلب ويتابع.
>
> الأدوار: `SELLER` يطلب ويطلّع على طلبه؛ `FINANCIAL_ADMIN` يراجع ويعتمد ويعالج ويُغلق؛ `OPERATIONS_ADMIN` يطلّع تشغيلياً (لا اعتماد مالي).
>
> مرتبط بـ: [Payment State Machine](PAYMENT_STATE_MACHINE.md) (Ledger) · [Order State Machine](ORDER_STATE_MACHINE.md) · [Notification Matrix](NOTIFICATION_MATRIX.md)

## 1. حالات طلب التسوية

| الحالة | المعنى |
|---|---|
| `Requested` (PendingReview) | أنشأ البائع الطلب؛ بانتظار مراجعة المالية |
| `UnderReview` | استلمت المالية الطلب وتتحقق منه |
| `Approved` | اعتُمد مبلغ الطلب؛ بانتظار تنفيذ التحويل الخارجي |
| `Rejected` | رُفض لسبب موثّق (قابل لطلب جديد بعد التصحيح) |
| `Processing` | جارٍ تنفيذ التحويل الخارجي (External Transfer) |
| `Completed` | تم التحويل وتسجيل مرجعه؛ أُغلق الطلب |
| `Cancelled` | أُلغي الطلب (بائع/مالية/نظام قبل الاكتمال) بسبب موثّق |

## 2. مخطط الحالة (Mermaid)

```mermaid
stateDiagram-v2
    [*] --> Requested : SELLER ينشئ طلب تسوية
    Requested --> UnderReview : FINANCIAL_ADMIN يستلم
    UnderReview --> Approved : FINANCIAL_ADMIN اعتماد المبلغ
    UnderReview --> Rejected : FINANCIAL_ADMIN رفض بسبب
    Approved --> Processing : بدء التحويل الخارجي
    Processing --> Completed : تسجيل مرجع التحويل وإغلاق
    Requested --> Cancelled : SELLER/ADMIN إلغاء موثق
    UnderReview --> Cancelled : FINANCIAL_ADMIN إلغاء موثق
    Approved --> Cancelled : قبل بدء التحويل فقط
    Rejected --> [*]
    Completed --> [*]
    Cancelled --> [*]
```

## 3. حساب المبلغ المؤهل (Eligible Amount) — PROPOSED

```
Eligible = Σ (Seller Orders المكتملة Completed للبائع وغير المشمولة بطلب تسوية سابق)
           − العمولات المستحقة على تلك الطلبات (Q-08)
           − المبالغ المجمدة: Disputed مفتوح / Refunded قيد التنفيذ / محجوزة بقرار نزاع (Q-14)
           − أي مبالغ سبق تسويتها أو أُعيدت
```

| البند | المعالجة | المرجع |
|---|---|---|
| طلبات `Completed` غير مسوّاة | تُحتسب إجمالياتها الفرعية (Allocations من Verified) | PAYMENT §8/§9 |
| عمولة المنصة | تُستقطع بنسبة/أساس معتمدين (Q-08) وتُثبت قيدياً | PAYMENT §9 |
| طلبات `Disputed`/`Pending` (`Paid`..`InDelivery`) | مستبعدة حتى الاكتمال/الحسم | ORDER |
| مبالغ مشمولة بطلب سابق (أي حالة غير Rejected/Cancelled) | مستبعدة لمنع الازدواج | Unique/حالة الطلبات |
| حدّ أدنى للدفع ودورية التسوية | **Q-13 (قرار مالي مطلوب)** — لا رقم افتراضي | §9 |

- الطلب يعرض للبائع تفصيل التجميع (قائمة الطلبات المؤهلة + العمولة + الصافي) قبل التأكيد؛ أي اختلاف لاحق يُراجع عبر Reconciliation (§6) لا عبر تعديل صامت.

## 4. التدفق الكامل (Flow)

1. **Seller Requests:** ينشئ البائع طلباً من لوحة مستحقاته — يُحسب Eligible لحظياً (§3)، ويُجمَّد نطاق الطلبات المشمولة (لا تدخل طلباً آخر طالما الطلب قائماً غير مرفوض/ملغي).
2. **Finance Reviews (`UnderReview`):** `FINANCIAL_ADMIN` يتحقق من المطابقة مع Ledger (Seller Payable) وأي نزاعات/ردود مفتوحة.
3. **Approval (`Approved`):** اعتماد المبلغ الصافي ووسيلة التحويل المعتمدة تشغيلياً (بنك/محفظة/نقد عند نقطة — **Q-13 للوسائل**). لا مال يُحرَّك داخل المنصة هنا؛ القرار دفتري.
4. **Processing (تحويل خارجي):** تنفّذ المالية التحويل خارج النظام، والحالة `Processing` أثناء التنفيذ/الانتظار.
5. **Completion (`Completed`):** عند تأكد التنفيذ: تسجيل `transfer_reference` + `method` + `executed_at`، وإغلاق الطلب، وتسوية القيود الدفترية (§5).
6. **Rejection/Cancel:** بسبب إلزامي وتحرير تجميد الطلبات المشمولة لتعود مؤهلة لطلب لاحق.

## 5. الأثر على Ledger (Ledger Impact)

| المرحلة | القيد المقترح (ذو حدين، متوازن دائماً) |
|---|---|
| Verified (سابقاً) | Dr `CLEARING_RECEIPTS` / Cr `SELLER_PAYABLE:{seller}` (إجمالي فرعي) |
| عند اكتمال طلب البائع | Dr `SELLER_PAYABLE:{seller}` / Cr `COMMISSION_INCOME` (عمولة Q-08) + Cr `SELLER_PAYABLE_NET:{seller}` (الصافي) |
| طلب التسوية (Requested..Approved) | لا قيد جديد — تعليم/تجميد التزام ضمن `SELLER_PAYABLE_NET` مقابل Settlement Request |
| عند `Completed` | Dr `SELLER_PAYABLE_NET:{seller}` / Cr `CASH_BANK_OUT` (حسب وسيلة التحويل المسجلة) بالمبلغ الصافي ومرجع التحويل |
| عند ردّ/نزاع لاحق لطلب مسوّى | قيود عكسية جديدة بسلسلة مرجعية كاملة؛ لا تعديل للقيود السابقة |

> كل قيد:ref (طلب تسوية، Seller Order(s)، مرجع تحويل) ومجموع Dr = Cr. التسوية `Completed` نهائية؛ أي تصحيح لاحق = قيد جديد (Adjustment) لا كتابة فوق التاريخ.

## 6. المطابقة والإغلاق (Reconciliation & Close)

- دورة مطابقة دورية (مالية): كشوف التحويلات الخارجية مقابل طلبات `Completed` بمراجعها؛ أي فجوة = Exception (EXC-13) تفتح تحقيقاً قبل أي طلب جديد لنفس البائع بذات النطاق.
- إغلاق الطلب عند `Completed` يتطلب: مرجع تحويل غير مكرر (Unique)، وسيلة مسجلة، وتوقيت تنفيذ. الطلب بلا مرجع لا يُغلق (`ERR_VALIDATION`).
- تقارير: مستحقات مفتوحة لكل بائع، عمولات محصّلة، فروقات مطابقة — تُعرض لـ FINANCIAL_ADMIN (وPLATFORM_ADMIN للرقابة).

## 7. جدول الانتقالات

| Current | Next | Actor | Preconditions | DB Changes | Notifications | Audit |
|---|---|---|---|---|---|---|
| — | `Requested` | `SELLER` Approved | Eligible > 0؛ لا طلب قائم لنفس النطاق | Insert settlement + ربط Seller Orders المشمولة | In-App لـ FINANCIAL_ADMIN | `SETTLEMENT_REQUESTED` |
| `Requested` | `UnderReview` | `FINANCIAL_ADMIN` | استلام صريح | Update status, reviewer | للبائع: قيد المراجعة | `SETTLEMENT_UNDER_REVIEW` |
| `UnderReview` | `Approved` | `FINANCIAL_ADMIN` | مطابقة Ledger سليمة | Update status, approved_amount, method | للبائع: اعتُمدت تسويتك | `SETTLEMENT_APPROVED` |
| `UnderReview` | `Rejected` | `FINANCIAL_ADMIN` | سبب إلزامي | Update status, reason؛ تحرير التجميد | للبائع: سبب الرفض | `SETTLEMENT_REJECTED` |
| `Approved` | `Processing` | `FINANCIAL_ADMIN` | بدء تحويل خارجي فعلي | Update status, initiated_at | — | `SETTLEMENT_PROCESSING` |
| `Processing` | `Completed` | `FINANCIAL_ADMIN` | `transfer_reference` + `method` مسجلان وفريدان | Update status, executed_at؛ قيود §5 | للبائع: تم تحويل مستحقاتك بالمرجع | `SETTLEMENT_COMPLETED` |
| `Requested`/`UnderReview`/`Approved` | `Cancelled` | `SELLER` (طلبه قبل Processing) أو `FINANCIAL_ADMIN` | سبب موثّق؛ لم يبدأ تحويل | Update status, reason؛ تحرير التجميد | للطرف الآخر | `SETTLEMENT_CANCELLED` |

## 8. قواعد ملزمة

1. لا تسوية بلا طلبات `Completed` مؤهلة صافية بعد العمولة والمجمّدات.
2. مرجع تحويل فريد لكل تسوية مكتملة؛ لا إغلاق بمرجع مكرر.
3. فصل مهام: الطالب (بائع) ≠ المعتمد/المنفّذ مالياً (`FINANCIAL_ADMIN`).
4. لا ادعاء Escrow؛ التحويل خارجي مسجَّل بالمرجع والوسيلة فقط.
5. أي مبلغ متنازع عليه يُستبعد من Eligible حتى الحسم (Q-14).

## 9. أسئلة قرار مفتوحة

- **Q-08:** العمولة (نسبة/أساس/فئة/توقيت إثبات).
- **Q-13:** وسائل التحويل المعتمدة، الحدّ الأدنى للدفع، الدورية (حسب الطلب مقابل مجدول)، ومتطلبات بيانات حساب البائع.
- **Q-14:** أثر حسم النزاع/الرد على تسوية سابقة أو قائمة.
