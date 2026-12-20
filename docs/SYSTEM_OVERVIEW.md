# نظرة عامة على النظام — Sudan Agricultural Marketplace

> **مرحلة:** Phase 0 — وثائق معمارية فقط. لا يوجد كود تنفيذي (implementation) في هذه المرحلة.
> **اللغة:** عربي مع مصطلحات تقنية إنجليزية بين قوسين حيث يلزم.
> **وثائق مرتبطة:** [ARCHITECTURE.md](ARCHITECTURE.md) · [DATABASE_DESIGN.md](DATABASE_DESIGN.md) · [SECURITY_MODEL.md](SECURITY_MODEL.md) · [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md) · [RISK_REGISTER.md](RISK_REGISTER.md) · [ADR-001](ADR/ADR-001-modular-monolith.md)

---

## 1. الغرض والنطاق

منصة سوق إلكتروني زراعي متعدد البائعين (multi-vendor marketplace) تربط البائعين والمزارعين في السودان بالمشترين الأفراد والشركات. تهدف المنصة إلى عرض المنتجات الزراعية، إتمام الطلبات، حجز المخزون، التحقق اليدوي من المدفوعات (manual payment verification)، واحتساب العمولات والتسويات (commissions / settlements) للبائعين.

### 1.1 نطاق الإطلاق الأول (MVP scope)

| البند | الوصف |
|---|---|
| المنطقة الجغرافية | **Dongola / Northern State (الولاية الشمالية) أولاً** — التوسع الجغرافي لاحقاً |
| نموذج البيع | متعدد البائعين (multi-vendor): كل بائع مستقل بمتجره ومخزونه وأسعاره |
| المشترون | أفراد (BUYER) وشركات/تجار (BUSINESS_BUYER) |
| البائعون | مزارعون وأصحاب متاجر زراعية (SELLER) مرتبطون بـ farms و stores |
| الدفع في MVP | تحويل بنكي يدوي (bank transfer) مع رفع إيصال (receipt upload) ومراجعة بشرية — انظر [ADR-004](ADR/ADR-004-payment-verification-manual.md) |
| خارج MVP | مدفوعات إلكترونية تلقائية (Stripe/PayPal/cards) — **يُمنع افتراضها**؛ انظر القسم 1.3 |

> قرار مفتوح Q-01: هل النطاق الجغرافي الدقيق للإطلاق هو مدينة Dongola فقط أم الولاية الشمالية كاملة؟ يؤثر على قواعد الشحن (logistics) ومناطق التوصيل (delivery zones).

### 1.2 أهداف MVP القابلة للقياس

| # | الهدف |
|---|---|
| G1 | تمكين بائع موثّق من إنشاء متجر وعرض منتجات مع مخزون دقيق |
| G2 | تمكين مشترٍ من الشراء من عدة بائعين ضمن Parent Order واحد مع Seller Order منفصل لكل بائع |
| G3 | منع البيع الزائد (overselling) عبر حجز مخزون ذري (atomic reservation) — انظر [ADR-002](ADR/ADR-002-inventory-locking.md) |
| G4 | التحقق اليدوي من كل دفعة قبل تأكيد الطلب (upload ≠ confirmation) |
| G5 | سجل مالي غير قابل للتعديل (immutable ledger) يتيح حساب عمولات وتسويات البائعين بأثر رجعي قابل للتدقيق |
| G6 | عزل كامل بين البائعين (seller isolation) في البيانات والصلاحيات |

### 1.3 قواعد ثابتة (Canonical Conventions)

- **الأدوار (Roles):** `GUEST, BUYER, BUSINESS_BUYER, SELLER, OPERATIONS_ADMIN, FINANCIAL_ADMIN, PLATFORM_ADMIN` — فقط هذه الأدوار.
- **هيكل الطلب (Order structure):** Parent Order واحد للمشتري + Seller Order واحد لكل بائع (child/sub-order).
- **المدفوعات:** تحقق يدوي فقط (manual verification). لا بطاقات (no card storage)، لا ادعاء ضمان ائتماني (no escrow claims)، لا افتراض Stripe/PayPal.
- **اللغة المالية:** كل حركة مالية قيد دفتر أستاذ (ledger entry)؛ التصحيح بقيد عكسي (reversal entry) فقط.
- أي بند تجاري/قانوني غير مؤكد يُعلَّم **"قرار مفتوح Q-xx"** وليس حقيقة.

---

## 2. الفاعلون (Actors)

| الفاعل | الدور (Role) | الوصف والصلاحيات الأساسية |
|---|---|---|
| زائر | GUEST | تصفح المنتجات والبائعين والبحث دون شراء؛ لا يرى أسعار التسوية أو بيانات بائعين آخرين |
| مشترٍ فرد | BUYER | إنشاء cart، إنشاء طلب (Parent Order)، رفع إيصالات دفعه، تتبع طلباته، التقييمات |
| مشترٍ تجاري | BUSINESS_BUYER | كـ BUYER + إمكانات تجارية تُحدَّد لاحقاً — قرار مفتوح Q-10 (أسعار جملة؟) |
| بائع | SELLER | إدارة farms/stores الخاصة به فقط، المنتجات والمخزون، استلام Seller Orders، تجهيز الشحنات، رؤية عمولاته وتسوياته |
| مشرف عمليات | OPERATIONS_ADMIN | إدارة البائعين والمنتجات والطلبات واللوجستيات والإعلانات (content)؛ **لا صلاحية مالية** |
| مشرف مالي | FINANCIAL_ADMIN | مراجعة إيصالات الدفع، الاعتماد/الرفض، التسويات، تقارير دفتر الأستاذ؛ **لا صلاحية تشغيلية على المحتوى** |
| مشرف منصة | PLATFORM_ADMIN | إدارة المستخدمين والأدوار والإعدادات والأمن؛ أعلى صلاحية، خاضع لتدقيق صارم |

فصل الواجبات (separation of duties) بين OPERATIONS_ADMIN و FINANCIAL_ADMIN إلزامي — انظر [SECURITY_MODEL.md](SECURITY_MODEL.md).

فاعلون خارج الأدوار أعلاه (مثل شركة نقل خارجية/سائق توصيل) إن وُجدوا يكونون خارج المنصة في MVP (تنسيق يدوي) حتى يُبتّ فيهم — قرار مفتوح Q-14.

```mermaid
flowchart LR
    GUEST --> CATALOG["كتالوج / بحث المنتجات"]
    BUYER --> CATALOG
    BUYER --> CART["Cart + Parent Order"]
    BUSINESS_BUYER --> CART
    SELLER --> STORE["متجر SELLER الخاص"]
    SELLER --> SORDER["Seller Orders الخاصة به"]
    OPERATIONS_ADMIN --> OPS["عمليات: بائعون، منتجات، لوجستيات"]
    FINANCIAL_ADMIN --> FIN["مالية: إيصالات، عمولات، تسويات"]
    PLATFORM_ADMIN --> SYS["منصة: مستخدمون، أدوار، إعدادات"]
    FIN --> LEDGER[("Ledger<br/>غير قابل للتعديل")]
    LEDGER --> SORDER
```

---

## 3. نموذج الأعمال متعدد البائعين (Multi-vendor model)

- كل **SELLER** يملك: حساباً موثقاً، مزرعة أو أكثر (farms)، متجراً أو أكثر (stores)، كتالوج منتجات (catalog/products) خاصاً به، ومخزوناً مستقلاً (inventory) لكل منتج/متجر.
- المشتري قد يشتري من بائعين متعددين في عملية شراء واحدة: ينشأ **Parent Order** واحد (رؤية المشتري والملكية العامة) و **Seller Order** لكل بائع (رؤية البائع ودورة حياته المستقلة: تأكيد، تجهيز، شحن، تسليم).
- حالة الـ Parent Order مشتقة (derived) من حالات الـ Seller Orders وفق قواعد آلة الحالات — انظر وثيقة ORDER_STATE_MACHINE.md (مخطط لها) و [ARCHITECTURE.md](ARCHITECTURE.md).
- **عزل البائع (Seller isolation):** لا يرى أي بائع بيانات بائع آخر (منتجات غير معلنة؟ مخزون، طلبات، عملاء، تسويات) — قاعدة أمنية حرجة، انظر [SECURITY_MODEL.md](SECURITY_MODEL.md) و [DATABASE_DESIGN.md](DATABASE_DESIGN.md).

---

## 4. تدفقات القيمة (Value flows)

### 4.1 تدفق الشراء والدفع (Purchase flow)

```mermaid
sequenceDiagram
    participant B as BUYER / BUSINESS_BUYER
    participant P as المنصة Orders+Inventory
    participant S as SELLER
    participant F as FINANCIAL_ADMIN
    participant L as Ledger
    B->>P: إنشاء Cart (منتجات من بائعين متعددين)
    B->>P: تأكيد الطلب → Parent Order + Seller Order لكل بائع
    P->>P: حجز المخزون (reserve) ذرياً لكل Seller Order
    P-->>B: إجمالي المستحق + تعليمات التحويل البنكي
    B->>P: رفع إيصال التحويل (receipt upload)
    Note over P,F: رفع الإيصال ≠ تأكيد دفع
    F->>P: مراجعة الإيصال: اعتماد (approve) أو رفض (reject)
    alt اعتماد
        P->>L: قيود دفتر الأستاذ (its debit/credit)
        P->>S: إشعار بتأكيد الدفع → تجهيز الطلب
    else رفض
        P->>P: تحرير الحجز أو إبقاؤه حسب سياسة — قرار مفتوح Q-13
    end
```

### 4.2 تدفق البائع والتسوية (Seller & settlement flow)

```mermaid
sequenceDiagram
    participant S as SELLER
    participant P as المنصة Orders/Logistics
    participant F as FINANCIAL_ADMIN
    S->>P: نشر منتجات + مخزون في متجره
    P->>S: Seller Order جديد (بعد تأكيد الدفع)
    S->>P: تجهيز وشحن (تحديث حالة logistics)
    P-->>B: تأكيد استلام المشتري — آليته قرار مفتوح Q-14
    P->>P: احتساب العمولة (commission) وتسوية مستحقة (settlement generated)
    F->>P: مراجعة واعتماد التسوية → صرف يدوي خارجي موثق في النظام
```

### 4.3 تدفقات مالية (Financial flows)

| التدفق | من → إلى | القيد المحاسبي |
|---|---|---|
| دفع المشتري | BUYER → المنصة (تحويل بنكي خارجي، موثق بإيصال) | اعتماد مالي عند تحقق FINANCIAL_ADMIN فقط |
| مستحق البائع | المنصة → SELLER (بعد التسليم والعمولة) | قيد تسوية (settlement) في ledger |
| عمولة المنصة | مستحق SELLER → إيراد منصة | قيد عمولة (commission) منفصل في ledger |
| تصحيح/إلغاء | عكس (reversal entry) | قيد معاكس؛ ممنوع التعديل/الحذف |
| إرجاع/استرداد | حسب السياسة — قرار مفتوح Q-07 | قيد عكسي مرتبط بالطلب الأصلي |

تفاصيل الجداول وعدم القابلية للتعديل: [DATABASE_DESIGN.md](DATABASE_DESIGN.md) و [ADR-003](ADR/ADR-003-ledger-immutability.md).

---

## 5. خارطة النطاق: MVP مقابل Phase 2 مقابل Future

| المجال | MVP (إطلاق Dongola/Northern State) | Phase 2 | Future (مستقبلي) |
|---|---|---|---|
| الجغرافيا | Dongola/Northern State فقط | ولايات إضافية تدريجياً | تغطية وطنية |
| البائعون | تسجيل وتوثيق يدوي بإشراف OPERATIONS_ADMIN | بوابات تسجيل ذاتية أوسع | تكاملات خارجية |
| المنتجات والبحث | كتالوج + بحث أساسي (search بسيط) | بحث متقدم، فلاتر، ترتيب ذكي، خرائط موقع المزرعة (PostGIS) | توصيات (recommendations) |
| الطلب | Parent Order + Seller Orders، دفع يدوي، تتبع حالات | سياسات إرجاع/استرداد كاملة | طلبات دورية/اشتراكات؟ — قرار مفتوح |
| المخزون | حجز ذري، منع overselling | تنبيهات إعادة طلب، مخزون متعدد المستودعات ؟ | تنبؤ طلب (forecasting) |
| الدفع | تحويل بنكي + إيصال + مراجعة بشرية | طرق دفع مؤكدة قانونياً/تجارياً فقط بعد اعتماد (قرار مفتوح Q-03) | تكاملات دفع رسمية معتمدة — **غير مفترضة** |
| اللوجستيات | إسناد يدوي/تنسيق خارجي، تحديث حالات | تكامل ناقلين ؟ | تتبع لحظي (tracking) |
| المالية | Ledger + عمولات يدوية الإعداد + تسويات يدوية الاعتماد | تقارير متقدمة، كشوفات دورية | فوترة إلكترونية ؟ — قرار مفتوح Q-12 |
| الإشعارات | بريد/داخل المنصة أساسي | SMS/WhatsApp ؟ — قرار مفتوح | إشعارات لحظية متقدمة |
| التقييمات | تقييم مشترٍ لبائع/منتج بعد تسليم موثق | مضاد الاحتيال (anti-fraud) أعمق | سمعة/تصنيفات موثقة عبر أطراف ثالثة ؟ |
| إدارة المحتوى | لوحة OPERATIONS_ADMIN أساسية | أدوات تسويق، عروض، كوبونات ؟ | — |

> **قاعدة:** أي بند في Phase 2/Future لا يُعدّ التزاماً؛ لا يُبنى إلا بعد قرار ADR جديد. تحديداً، مدفوعات البطاقات/البوابات الإلكترونية **مثبتة خارج MVP** ولا يجوز ذكرها كميزة متاحة.

---

## 6. الافتراضات (Assumptions)

| # | الافتراض | الأساس / ملاحظة |
|---|---|---|
| A1 | يوجد على الأقل بنك واحد يقبل التحويلات من المشترين ويتيح للمشتري إرفاق إيصال | يحتاج تأكيداً — Q-03 |
| A2 | يمكن تشغيل مراجعة إيصالات بشرية ضمن SLA مقبول تجارياً | SLA غير محدد — Q-13 |
| A3 | البائعون قادرون على تجهيز وشحن منتجاتهم ضمن نطاق جغرافي محدود دون تكامل ناقل آلي | MVP يدوي وخلف الكواليس |
| A4 | اتصال إنترنت/هاتف كافٍ لاستخدام الويب في Dongola/Northern State | اختبار ميداني مطلوب — انظر [RISK_REGISTER.md](RISK_REGISTER.md) R-05 |
| A5 | المنتجات زراعية موسمية؛ توافرها (availability) متغير | الموسمية تُدار بالمخزون وحالات المنتج |
| A6 | الفريق الإنمائي صغير نسبياً؛ تعقيد microservices/Kubernetes غير مبرر في MVP | انظر [ADR-001](ADR/ADR-001-modular-monolith.md) |

---

## 7. القرارات المفتوحة (Open Questions)

> كل بند أدناه **غير مؤكد** ويجب حسمه قبل/أثناء Phase 1. لا يجوز تحويله إلى حقيقة في وثائق لاحقة دون قرار موثق.

| ID | السؤال | الأثر على التصميم |
|---|---|---|
| Q-01 | النطاق الجغرافي الدقيق: Dongola فقط أم Northern State كاملة؟ | logistics zones, delivery fees |
| Q-02 | المتطلبات القانونية والتراخيص لتشغيل سوق إلكتروني وتسويات في السودان؟ (جهة مرخِّصة، تسجيل تجاري، ضريبة) | الامتثال، نموذج التسوية — انظر [RISK_REGISTER.md](RISK_REGISTER.md) R-01, R-07 |
| Q-03 | طرق/بنوك التحويل المعتمدة فعلياً للمدفوعات في MVP؟ | تعليمات الدفع، إثبات الإيصال — [ADR-004](ADR/ADR-004-payment-verification-manual.md) |
| Q-04 | نسبة عمولة المنصة (%) وهل تختلف حسب فئة المنتج (category) أو البائع؟ | commissions module — [ARCHITECTURE.md](ARCHITECTURE.md) |
| Q-05 | من يتحمل تكاليف الشحن وكيف تُحسب (مسافة/وزن/ثابت)؟ | cart/order totals, settlements |
| Q-06 | دورة التسوية للبائع (مثلاً أسبوعية؟) والحد الأدنى للصرف (minimum payout)؟ | settlements module |
| Q-07 | سياسة الإلغاء والإرجاع والاسترداد (returns/refunds): متى وكيف ومن يتحمل التكلفة؟ | orders/payments/ledger reversals |
| Q-08 | مدة حجز المخزون (reservation TTL) قبل تحريره عند عدم الدفع؟ | inventory — [ADR-002](ADR/ADR-002-inventory-locking.md) |
| Q-09 | آلية التحقق من هوية البائع (KYC) والجهة المسؤولة عنه؟ | sellers, accesscontrol |
| Q-10 | هل توجد أسعار تجارية خاصة (business pricing) لـ BUSINESS_BUYER في MVP أم معاملة موحدة؟ | catalog/products/cart |
| Q-11 | لغات الواجهة في MVP: عربية فقط أم عربية/إنجليزية؟ | frontend (Next.js) |
| Q-12 | المعالجة الضريبية (ضرائب/رسوم) على البيع والعمولات والتسويات؟ | ledger/commissions |
| Q-13 | SLA مراجعة الإيصالات وسياسة الرفض/إعادة الرفع وتحرير الحجز؟ | payments, inventory TTL |
| Q-14 | آلية تأكيد التسليم (delivery confirmation) ومن ينفذ التوصيل فعلياً في MVP؟ | logistics, orders |
| Q-15 | حدود مسؤولية المنصة عن جودة/سلامة المنتجات الزراعية وشكاوى المشترين؟ | reviews, operations, قانوني |
| Q-16 | متطلبات حماية البيانات الشخصية وفترات الاحتفاظ والتخلص من الإيصالات/المستندات؟ | security, audit, MinIO |
| Q-17 | نهج المصادقة المعتمد: رموز عديمة الحالة (stateless tokens) مقابل جلسات؟ | قرار معلَّق DECISION NEEDED — انظر [SECURITY_MODEL.md](SECURITY_MODEL.md) |

---

## 8. التداعيات المعمارية المباشرة

| القرار/القيد | أثره |
|---|---|
| Multi-vendor + Seller isolation | فصل صارم للبيانات والصلاحيات لكل SELLER في كل module |
| Parent Order + Seller Orders | نموذج طلب مركّب؛ حالات مستقلة لكل بائع |
| دفع يدوي | وحدة payments منفصلة، حالة "بانتظار التحقق" إلزامية، لا تأكيد آلي |
| Ledger غير قابل للتعديل | كل العمليات المالية قيود متوازنة قابلة للعكس فقط |
| نطاق جغرافي محدود | PostGIS اختياري في MVP لكن المصمم من البداية للخرائط لاحقاً |
| فريق صغير + سرعة إطلاق | Modular Monolith + API-First، بلا microservices/Kubernetes — [ADR-001](ADR/ADR-001-modular-monolith.md) |

**الوثائق التالية تفصّل كل مجال:** [ARCHITECTURE.md](ARCHITECTURE.md) للوحدات والحدود · [DATABASE_DESIGN.md](DATABASE_DESIGN.md) للبيانات · [SECURITY_MODEL.md](SECURITY_MODEL.md) للأمن والصلاحيات · [RISK_REGISTER.md](RISK_REGISTER.md) للمخاطر · [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md) للإصدارات.
