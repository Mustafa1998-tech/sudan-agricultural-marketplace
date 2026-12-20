# Product Moderation Workflow — اعتدال المنتجات

> Phase 0 — توثيق فقط. البائع ينشئ ويعدّل منتجاته؛ `OPERATIONS_ADMIN` يعتمد/يرفض/يعلّق. لا منتج منشور للمشترين قبل `Approved` ثم `Published`.
>
> الأدوار: `SELLER` (مالكه فقط)، `OPERATIONS_ADMIN` (اعتدال)، `BUYER`/`BUSINESS_BUYER` (عرض المنشور فقط).
>
> مرتبط بـ: [Seller Onboarding](SELLER_ONBOARDING_WORKFLOW.md) · [Inventory Workflow](INVENTORY_WORKFLOW.md) · [Notification Matrix](NOTIFICATION_MATRIX.md)

## 1. حالات المنتج

```text
Draft → Submitted → UnderReview → Approved → Published
                     │                │
                     └──→ Rejected ←──┘ (مع سبب، قابل لإعادة الإرسال)
Published → Suspended → (Republished عبر إعادة مراجعة أو رفع تعليق — §5)
Published → Hidden (إخفاء تشغيلي/مؤقت دون رفض نهائي)
```

## 2. مخطط الحالة (Mermaid)

```mermaid
stateDiagram-v2
    [*] --> Draft : SELLER ينشئ
    Draft --> Submitted : SELLER يرسل للمراجعة
    Submitted --> UnderReview : OPERATIONS_ADMIN يستلم
    UnderReview --> Approved : OPERATIONS_ADMIN اعتماد
    UnderReview --> Rejected : OPERATIONS_ADMIN رفض بسبب
    Rejected --> Draft : SELLER يصحح Q-11
    Draft --> Submitted : إعادة إرسال بعد التصحيح
    Approved --> Published : SELLER ينشر أو نشر تلقائي مقترح
    Published --> Suspended : OPERATIONS_ADMIN تعليق بسبب
    Published --> Hidden : OPERATIONS_ADMIN / SELLER إخفاء مؤقت
    Suspended --> UnderReview : إعادة مراجعة Republish
    Hidden --> Published : إظهار وفق §5
    UnderReview --> Published : عند اعتماد تعديل جوهري Q-11
```

## 3. من يفعل ماذا

| الإجراء | الفاعل | الحالة المسموحة | ملاحظة |
|---|---|---|---|
| إنشاء منتج | `SELLER` في `Approved` فقط | — (ينشأ `Draft`) | منتج بائع غير معتمد ممنوع `ERR_FORBIDDEN` |
| تعديل مسودة | `SELLER` المالك فقط | `Draft`, `Rejected` | لا تعديل على منشور دون القواعد §5 |
| إرسال للمراجعة | `SELLER` المالك | `Draft` | يتطلب اكتمال حقول المراجعة §4 |
| استلام/مراجعة، اعتماد، رفض | `OPERATIONS_ADMIN` فقط | `Submitted`, `UnderReview` | سبب الرفض إلزامي §6 |
| نشر (`Published`) | `SELLER` من `Approved` — أو نشر تلقائي عند الاعتماد | `Approved` | **مقترح: نشر يدوي من البائع بعد الاعتماد** (Q-11b) |
| تعليق/إخفاء | `OPERATIONS_ADMIN` (تعليق)، `SELLER`/`OPERATIONS_ADMIN` (إخفاء مؤقت) | `Published` | سبب موثّق للتعليق |
| عرض للمشترين | النظام | `Published` فقط | غير المنشور غير مرئي ولا قابل للشراء |
| شراء | `BUYER`/`BUSINESS_BUYER` | `Published` + مخزون متاح | عبر Checkout فقط (انظر INVENTORY S2) |

## 4. الحقول الخاضعة للمراجعة (Fields Requiring Review)

| الفئة | الحقول | مراجعة إلزامية عند الإرسال؟ |
|---|---|---|
| الأساسي | الاسم (عربي)، الوصف، الفئة (Category)، الوحدة (كغ/حبة/...) | نعم |
| التجاري | السعر والعملة، الكمية المتوفرة الأولية | نعم (السعر عند الإرسال؛ انظر §5 للتعديل اللاحق) |
| الصورة | صورة المنتج الرئيسية (ملف) | نعم — مقترح: صورة واحدة على الأقل قبل النشر (**Q-12**) |
| الجودة/الامتثال النصي | ادعاءات صحية/منشأ/عضوي إن وُجدت في الوصف | نعم — تُحذف/تُرفض الادعاءات غير الموثقة (Q-12) |
| الموقع | مزرعة/منطقة الإنتاج المرتبطة | نعم (من ملف البائع المعتمد) |
| SKU/باركود داخلي | اختياري للبائع | لا (داخلي) |

- **Q-12 (قرار مطلوب):** القائمة النهائية للحقول الخاضعة للمراجعة — خاصة إلزامية الصورة، والادعاءات المنظمة، وأي شهادات تتطلب إثباتاً. لا تُفترض متطلبات قانونية غير معتمدة.

## 5. قواعد تعديل السعر والمخزون بعد النشر (PROPOSED — Q-11)

| التعديل على منتج `Published` | القاعدة المقترحة | القرار |
|---|---|---|
| تعديل كمية المخزون المتاح (`stock_total` Adjustment) | **حرّ للبائع المالك بأثر فوري** مع Audit وReason (INVENTORY S9/S10)؛ لا إعادة مراجعة | مقترح |
| تعديل سعر خفض (تخفيض) | فوري مع Audit + إعادة حساب للسلة لاحقاً عند Checkout؛ طلبات قائمة لا تتأثر (Snapshot) | مقترح — **Q-11** |
| تعديل سعر رفع/جوهري، تغيير الاسم/الوصف/الفئة/الصورة | يحرّك المنتج إلى `UnderReview` (مع إبقاء النسخة المنشورة ظاهرة لحين البتّ؟ أو إخفاء؟ — **Q-11**) | **غير محسوم** |
| تعديل أثناء وجود طلبات بحالة حجز | السعر/المخزون لا يغيّر بنود الطلبات القائمة أبداً (Snapshot عند Checkout)؛ تعديل المخزون لا يمسّ المحجوز | ملزم التصميم |
| `Republish` بعد `Suspended` | إعادة مراجعة كاملة (UnderReview) قبل العودة للنشر؛ من `Hidden` المؤقت إظهار فوري بقرار من يُخفي | مقترح |

> **Q-11 (قرار مطلوب):** عتبة "التعديل الجوهري" للسعر، ومصير النسخة المنشورة أثناء إعادة المراجعة (إبقاء/إخفاء)، وحاجة تخفيض السعر لمراجعة من عدمها.
> **Q-11b:** نشر تلقائي عند الاعتماد مقابل نشر يدوي من البائع من حالة `Approved`.

## 6. أسباب الرفض (Rejection Reasons — Proposed Catalog)

| Code | السبب | تصحيح؟ |
|---|---|---|
| `INCOMPLETE_DATA` | حقول مراجعة ناقصة | نعم |
| `IMAGE_ISSUE` | صورة مفقودة/غير مناسبة/مضللة | نعم |
| `PRICE_ISSUE` | سعر غير منطقي/ناقص/عملة خاطئة | نعم |
| `MISLEADING_CLAIM` | ادعاء منشأ/جودة/صحة غير موثّق (Q-12) | نعم (حذف/إثبات) |
| `CATEGORY_ERROR` | فئة خاطئة | نعم |
| `POLICY_VIOLATION` | محتوى مخالف لسياسة المنصة | حسب القرار |
| `OTHER` + نص | سبب آخر موثّق | حسب الملاحظة |

## 7. جدول الانتقالات

| Current | Next | Actor | Preconditions | DB Changes | Notifications | Audit |
|---|---|---|---|---|---|---|
| — | `Draft` | `SELLER` Approved | ملكية بائع معتمد | Insert product (seller_id) | — | `PRODUCT_CREATED` |
| `Draft` | `Submitted` | `SELLER` المالك | حقول §4 مكتملة | Update status, submitted_at | In-App لـ OPERATIONS_ADMIN | `PRODUCT_SUBMITTED` |
| `Submitted` | `UnderReview` | `OPERATIONS_ADMIN` | استلام صريح | Update status, reviewer | — | `PRODUCT_UNDER_REVIEW` |
| `UnderReview` | `Approved` | `OPERATIONS_ADMIN` | فحص §4 | Update status, reviewed_by/at | In-App للبائع: اعتُمد منتجك | `PRODUCT_APPROVED` |
| `UnderReview` | `Rejected` | `OPERATIONS_ADMIN` | سبب §6 إلزامي | Update status, reason, note | In-App للبائع: سبب الرفض وتصحيحه | `PRODUCT_REJECTED` |
| `Rejected` | `Draft` | `SELLER` المالك | — (تصحيح ثم إعادة إرسال) | Update status (سجل الرفض محفوظ) | — | `PRODUCT_RESUBMIT_READY` |
| `Approved` | `Published` | `SELLER` (مقترح Q-11b) | مخزون/سعر صالح | Update status, published_at | — | `PRODUCT_PUBLISHED` |
| `Published` | `Suspended` | `OPERATIONS_ADMIN` | سبب موثّق | Update status؛ إخفاء كتالوج فوري | In-App للبائع | `PRODUCT_SUSPENDED` |
| `Published` | `Hidden` | `SELLER` أو `OPERATIONS_ADMIN` | — | Update status (hidden_at) | للبائع إن أخفاه OPS | `PRODUCT_HIDDEN` |
| `Suspended` | `UnderReview` | `OPERATIONS_ADMIN` | طلب إعادة نشر/مراجعة | Update status | In-App للبائع | `PRODUCT_REPUBLISH_REVIEW` |
| `Hidden` | `Published` | مالك الإخفاء (SELLER/OPS) | لا مخالفة قائمة | Update status, published_at | — | `PRODUCT_REPUBLISHED` |

## 8. إعادة الإرسال (Resubmit)

بعد `Rejected`: يصحّح البائع الحقول المعنية فقط (مع بقاء سجل الرفض تاريخياً) ثم يعيد الإرسال من `Draft → Submitted`. لا حذف لسجل الرفض. التعليق (`Suspended`) يتطلب مراجعة OPS جديدة قبل أي `Published` لاحق.

## 9. أسئلة قرار مفتوحة

- **Q-11 / Q-11b:** عتبة التعديل الجوهري للسعر، مصير المنشور أثناء إعادة المراجعة، نشر تلقائي مقابل يدوي.
- **Q-12:** الحقول الإلزامية النهائية (صورة، ادعاءات منظمة، شهادات).
- حدود فئات المنتجات والوحدات (Catalog عند Phase 1).
