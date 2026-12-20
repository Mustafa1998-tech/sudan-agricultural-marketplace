# Seller Onboarding Workflow — تأهيل البائعين

> Phase 0 — توثيق فقط. التسجيل وحده لا يفعّل البيع؛ البيع يتطلب اعتماد `OPERATIONS_ADMIN` (PendingVerification → Approved).
>
> الأدوار: `GUEST` يسجّل؛ `SELLER` يكمل ويرسل؛ `OPERATIONS_ADMIN` يراجع ويعتمد/يرفض/يعلّق؛ `PLATFORM_ADMIN` يدير الأدوار عموماً.
>
> مرتبط بـ: [Product Moderation Workflow](PRODUCT_MODERATION_WORKFLOW.md) · [Notification Matrix](NOTIFICATION_MATRIX.md) · [EXCEPTION_SCENARIOS](EXCEPTION_SCENARIOS.md) (EXC-01)

## 1. حالات البائع

| الحالة | المعنى | البيع؟ |
|---|---|---|
| `Registered` | أنشأ الحساب (بيانات أساسية) ولم يكمل ملف البائع بعد | لا |
| `ProfileCompleted` | أكمل بيانات البائع/المزرعة/المتجر محلياً (Draft جاهز للإرسال) ولم يُرسل للتحقق بعد | لا |
| `PendingVerification` | أُرسل للمراجعة وبانتظار قرار `OPERATIONS_ADMIN` | لا |
| `Approved` | معتمد؛ يمكنه نشر منتجات (خاضعة للاعتدال) وقبول الطلبات | نعم |
| `Rejected` | رُفض لسبب موثّق؛ يمكنه التصحيح وإعادة الإرسال | لا |
| `Resubmission` *(اختياري/عند الحاجة)* | حالة وسيطة عند إعادة إرسال مرفوض — **Q-10a: اعتمادها كحالة مستقلة أم إعادة إلى `ProfileCompleted` مباشرة؟** | لا |
| `Suspended` | مجمّد بقرار تشغيلي؛ أثره التفصيلي في §6 (Q-10) | لا (مجمّد) |

## 2. مخطط الحالات (Mermaid)

```mermaid
stateDiagram-v2
    [*] --> Registered : GUEST يسجل حساب SELLER
    Registered --> ProfileCompleted : SELLER يكمل الملف
    ProfileCompleted --> PendingVerification : SELLER يرسل للتحقق
    PendingVerification --> Approved : OPERATIONS_ADMIN اعتماد
    PendingVerification --> Rejected : OPERATIONS_ADMIN رفض بسبب
    Rejected --> ProfileCompleted : SELLER يصحح ويعيد الإرسال Q-10a
    Rejected --> Resubmission : اختياري Q-10a
    Resubmission --> PendingVerification : إعادة إرسال
    Approved --> Suspended : OPERATIONS_ADMIN / PLATFORM_ADMIN
    Suspended --> Approved : رفع التعليق بقرار موثق
    Suspended --> [*] : إنهاء نهائي Q-10
    Approved --> [*]
```

## 3. بيانات التأهيل المطلوبة

| الكيان | الحقول المقترحة | إلزامي للإرسال للتحقق؟ |
|---|---|---|
| Seller (البائع/الحساب) | الاسم الكامل/الجهة، بريد، جوال، كلمة المرور (Hashed)، اللغة المفضلة | نعم للاسم والتواصل |
| Farm(s) (مزرعة/مزارع) | الاسم، المحافظة/المنطقة، العنوان النصي، نوع النشاط (محصولي/حيواني/مختلط — Catalog تشغيلي) | نعم: مزرعة واحدة على الأقل (مقترح) |
| Geo Location | نقطة جغرافية (Latitude/Longitude) — **مقترح: PostGIS Point (geometry(Point,4326))** | نعم للمزرعة الرئيسية (مقترح؛ الحسم التقني Phase 1) |
| Store (المتجر) | اسم المتجر (عربي)، وصف مختصر، شعار (اختياري)، ساعات العمل (اختياري) | نعم للاسم |
| Documents (المستندات) | **عند الحاجة فقط — Q-09** | لا تُفترض أي متطلبات قانونية؛ تُطلب مستندات محددة فقط بعد اعتماد قائمتها صراحة |

> **Q-09 (قرار مطلوب، قانوني/امتثال):** ما المستندات المطلوبة قانوناً/تشغيلياً لكل فئة بائع (فرد/شركة/تعاونية)؟ لا تُطلب مستندات في MVP قبل حسم هذه القائمة. ما يُجمع قبلها بيانات تشغيلية فقط (أعلاه).

## 4. خطوات مراجعة التشغيل (Operations Review Steps)

1. `OPERATIONS_ADMIN` يفتح قائمة `PendingVerification` (مرتبة زمنياً) ويعرض ملف البائع كاملاً (بدون مستندات حساسة زائدة عن الحاجة).
2. تحقق البيانات: اكتمال الحقول الإلزامية، صحة الموقع الجغرافي ضمن نطاق السودان التقريبي (فحص نطاقي مقترح لا قانوني)، عدم تكرار (جوال/بريد) لحساب بائع آخر.
3. تحقق المتجر: اسم غير مضلل، وصف غير مسيء، لا روابط/ادعاءات مخالفة للسياسة.
4. القرار: `Approved` (تفعيل بيع فوري + إشعار) أو `Rejected` بسبب إلزامي من §5 + ملاحظة قابلة للتنفيذ للمقدم.
5. كل قرار يُسجَّل في Audit (reviewer, قرار, سبب, ملاحظة, timestamp). لا اعتماد صامت.
6. مهلة مراجعة مستهدفة — **Q-10b (تشغيلي): قيمة SLA مقترحة للرد، لا تُعرض للمستخدم قبل اعتمادها.**

## 5. كتالوج أسباب الرفض (Rejection Reasons)

| Code | السبب | قابل للتصحيح بإعادة الإرسال؟ |
|---|---|---|
| `INCOMPLETE_PROFILE` | بيانات ناقصة | نعم |
| `INVALID_LOCATION` | موقع غير صحيح/ناقص | نعم |
| `STORE_INFO_ISSUE` | اسم/وصف متجر مضلل أو غير مطابق للسياسة | نعم |
| `DUPLICATE_ACCOUNT` | حساب بائع بنفس الجوال/البريد قائم | نعم (توحيد حساب) |
| `DOCUMENTS_MISSING` | مستندات مطلوبة (بعد اعتماد Q-09 فقط) ناقصة | نعم |
| `POLICY_VIOLATION` | مخالفة سياسة منصة موثقة | حسب القرار |
| `OTHER` + نص إلزامي | سبب آخر موثّق | حسب الملاحظة |

## 6. إعادة الإرسال والتفعيل والتعليق

### Resubmit (إعادة الإرسال)

- من `Rejected`: يصحّح البائع الحقول المعنية ويعيد الإرسال → تعود `PendingVerification` (أو عبر `Resubmission` إن اعتُمدت Q-10a). يُحتفظ بسجل الرفض السابق في سلسلة Audit كاملة.
- لا حذف لسبب الرفض السابق؛ تُظهر الواجهة للبائع ملاحظة المراجع عند كل محاولة.

### Activation of Selling (تفعيل البيع)

- عند `Approved` فقط: يُسمح بإنشاء منتجات (تبدأ كلها `Draft` وتخضع للاعتدال)، وقبول Seller Orders، واستلام عوائد التسوية لاحقاً.
- قبل ذلك أي محاولة نشر/قبول = `ERR_FORBIDDEN` (Seller غير معتمد).

### Suspension Effects (أثر التعليق) — PROPOSED (Q-10)

| الأثر | السلوك المقترح | الحالة |
|---|---|---|
| منتجات البائع المنشورة | تُخفى فوراً عن الكتالوج (`Hidden` تشغيلياً) ولا تُحذف | مقترح |
| طلبات جديدة | ممنوعة (Checkout بمنتجاته يفشل) | مقترح |
| طلبات جارية لم تُسلَّم بعد (In-Flight) | **Q-10: قرار مطلوب** — خيارات: (أ) إتمام عبر البائع تحت إشراف OPS، (ب) إلغاء/تحرير حجز وتحويل لـ OPERATIONS_ADMIN، (ج) تجميد حتى رفع التعليق. لا افتراض سلوك قبل الحسم | **غير محسوم** |
| مستحقات تسوية معلّقة | تُجمَّد (لا تُدفع) حتى حسم وضع البائع | مقترح |
| رفع التعليق | قرار `OPERATIONS_ADMIN`/`PLATFORM_ADMIN` موثّق بسبب؛ تعود المنتجات للظهور دون إعادة اعتدال كاملة؟ (مقترح: نعم ما لم تتغير الحقول الخاضعة للمراجعة) | مقترح |

## 7. جدول الانتقالات

| Current | Next | Actor | Preconditions | DB Changes | Notifications | Audit |
|---|---|---|---|---|---|---|
| — | `Registered` | `GUEST` → تسجيل | بريد/جوال فريد، قبول شروط مقترحة | Insert user + seller shell | تأكيد تسجيل | `SELLER_REGISTERED` |
| `Registered` | `ProfileCompleted` | `SELLER` (نفسه) | حقول إلزامية §3 مكتملة | Update profile/farm/store | — | `SELLER_PROFILE_COMPLETED` |
| `ProfileCompleted` | `PendingVerification` | `SELLER` | إرسال صريح | Update status, submitted_at | In-App لـ OPERATIONS_ADMIN | `SELLER_SUBMITTED` |
| `PendingVerification` | `Approved` | `OPERATIONS_ADMIN` | فحص §4 | Update status, reviewed_by/at | In-App للبائع: تم اعتمادك | `SELLER_APPROVED` |
| `PendingVerification` | `Rejected` | `OPERATIONS_ADMIN` | سبب من §5 إلزامي | Update status, reason, note | In-App للبائع: سبب الرفض وخطوات التصحيح | `SELLER_REJECTED` |
| `Rejected` | `ProfileCompleted`/`Resubmission` | `SELLER` | تصحيح الحقول | Update profile | — | `SELLER_RESUBMITTED` |
| `Approved` | `Suspended` | `OPERATIONS_ADMIN`/`PLATFORM_ADMIN` | سبب موثّق | Update status + إخفاء منتجات (§6) | In-App للبائع | `SELLER_SUSPENDED` |
| `Suspended` | `Approved` | كما أعلاه | قرار رفع موثّق | Update status + إظهار منتجات | In-App للبائع | `SELLER_REACTIVATED` |

## 8. فشل (Failure)

| السيناريو | الاستجابة |
|---|---|
| تكرار بريد/جوال عند التسجيل | `ERR_DUPLICATE` (EXC-01)؛ توجيه لاستعادة الوصول |
| إرسال ناقص | `ERR_VALIDATION` مع قائمة الحقول الناقصة |
| رفض دون سبب | `ERR_VALIDATION` — لا قرار ناقص |
| محاولة بيع قبل الاعتماد | `ERR_FORBIDDEN` |

## 9. أسئلة قرار مفتوحة

- **Q-09:** قائمة المستندات القانونية المطلوبة (عند الحاجة فقط) وفئات البائعين.
- **Q-10:** مصير الطلبات الجارية عند التعليق، وإنهاء البائع نهائياً، وقيمة SLA للمراجعة (Q-10b)، واعتماد حالة `Resubmission` المستقلة (Q-10a).
- اعتماد PostGIS Point كخيار تقني (Phase 1) مقابل أعمدة Lat/Lng بسيطة.
