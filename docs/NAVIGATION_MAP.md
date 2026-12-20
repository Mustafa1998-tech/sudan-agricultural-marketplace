# خريطة التنقل — Navigation Map

> **المرحلة:** Phase 0 — توثيق فقط (Docs Only) | **التصميم:** Mobile-First، عربي RTL. كل شاشة مشار إليها بـ ID من [Screen Catalog](SCREEN_CATALOG.md)، وكل إجراء بـ ID من [Button Actions Catalog](BUTTON_ACTIONS_CATALOG.md)، وكل رحلة من [Playbook](playbooks/USER_JOURNEY_AND_WORKFLOW_PLAYBOOK.md).
> **الأدوار:** `GUEST`، `BUYER`، `BUSINESS_BUYER`، `SELLER`، `OPERATIONS_ADMIN`، `FINANCIAL_ADMIN`، `PLATFORM_ADMIN`.

## 1. قواعد توجيه عامة (Routing Rules)

| الحالة | التوجيه (Redirect) |
|---|---|
| غير مسجل يطلب مساراً محمياً | `AUTH-02?returnUrl=<path>` — بعد نجاح الدخول يعود إلى `returnUrl` إن كان داخل صلاحية دوره، وإلا لوحة دوره (J-03) |
| مسجل بدور لا يملك صلاحية الشاشة | **حالة 403 عامة (Shared Unauthorized Component)** — ليست شاشة مستقلة ولا تحمل ID من PUB/AUTH/BUY/SEL/OPS/FIN/ADM. تعرض: رسالة + رابط للوحة دوره + رابط PUB-01. لا تكشف صلاحيات الشاشة المطلوبة |
| حساب ناقص ملف/تحقق | `AUTH-03` (Account Status) ثم الشاشة المناسبة للحالة (AUTH-04 أو SEL-02) |
| حساب موقوف | الجلسة تبقى للعرض المحدود في `AUTH-03` حسب سياسة التعليق؛ المناطق المحمية → 403/AUTH-03 |
| جلسة منتهية أثناء الاستخدام | احفظ الوجهة إن أمكن → `AUTH-02?returnUrl=...`، وأعد المحاولة بعد الدخول |
| `returnUrl` خارجي/خبيث | تجاهله (منع Open Redirect) → لوحة دور المستخدم |
| مسار غير موجود | صفحة 404 عامة (مكوّن مشترك، ليست شاشة catalog) برابط PUB-01 |

**فصل مناطق البائع/المشتري (Area Separation):** المشتري (`BUY-*`) لا يرى روابط `SEL-*`، والبائع لا يصل لـ `BUY-*` الخاصة بغيره ولا لـ `OPS/FIN/ADM`. البائع كمستهلك قد يملك حساباً مزدوج الدور (يُحسم بنموذج الأدوار/ADM-02) — إن وُجدت أدوار متعددة يظهر مبدّل منطقة (Buyer/Seller) في الهيدر، مع بقاء كل منطقة محمية بصلاحيتها. التبديل ليس تحويل صلاحية؛ الخادم يتحقق دائماً.

## 2. الزائر (Guest)

| النوع | الوجهات |
|---|---|
| التنقل الرئيسي (Main Nav) | PUB-01 الرئيسية، PUB-02 التصنيفات، بحث (PUB-03) |
| الهيدر (Header) | شعار→PUB-01، بحث، تصنيفات، زر تسجيل الدخول (AUTH-02)، زر إنشاء حساب (AUTH-01) |
| التنقل الجوال (Mobile Nav) | شريط سفلي/قائمة: الرئيسية PUB-01، التصنيفات PUB-02، البحث PUB-03، حسابي → AUTH-02 |
| الخبز الفتاتي (Breadcrumbs) | PUB-01 > PUB-02 > PUB-03 (عند فلتر)؛ PUB-01 > PUB-04؛ PUB-01 > PUB-05 > PUB-04 |
| المسارات المحمية | كل BUY/SEL/OPS/FIN/ADM → AUTH-02 |
| التحويل (Redirect) | إجراء مقيد (شراء) → AUTH-02 مع returnUrl (J-01/J-03) |

```mermaid
flowchart LR
  G[PUB-01 Home] --> C[PUB-02 Categories]
  G --> S[PUB-03 Search]
  C --> S
  S --> P[PUB-04 Product]
  G --> ST[PUB-05 Store]
  P --> ST
  ST --> SP[PUB-06 Seller Profile]
  P -. شراء/سلة .-> L[AUTH-02 Login + returnUrl]
  G -. حساب .-> R[AUTH-01 Register]
```

## 3. المشتري (Buyer / BUSINESS_BUYER)

| النوع | الوجهات |
|---|---|
| التنقل الرئيسي | PUB-01، PUB-02، PUB-03 (+ بحث) |
| الهيدر | بحث، تصنيفات، سلة (BUY-02 مع عدّاد)، طلباتي (BUY-05)، قائمة حساب: BUY-01، BUY-08، تسجيل الخروج (ACT-003) |
| التنقل الجوال | سفلي: الرئيسية PUB-01، التصنيفات PUB-02، السلة BUY-02، طلباتي BUY-05، حسابي BUY-01/BUY-08 |
| الخبز الفتاتي | PUB-01 > BUY-02 > BUY-03 > BUY-04؛ حسابي > BUY-05 > BUY-06 > BUY-07 |
| المسارات المحمية | BUY-01..08 (+ AUTH-03/04)؛ SEL/OPS/FIN/ADM → 403 مشترك |
| التحويل | ملف ناقص عند Checkout → AUTH-04 ثم العودة لـ BUY-03 (J-04/J-08) |

```mermaid
flowchart LR
  H[PUB-01/02/03] --> P[PUB-04]
  P -->|ACT-005 AddToCart| CART[BUY-02 Cart]
  CART -->|ACT-006/007| CART
  CART --> CHECK[BUY-03 Checkout]
  CHECK -->|ACT-008 CreateOrder| PAY[BUY-04 Payment Receipt]
  PAY --> ORDER[BUY-06 Order & Tracking]
  ORDER --> REV[BUY-07 Review]
  D[BUY-01 Dashboard] --> LIST[BUY-05 Orders]
  LIST --> ORDER
  D --> PROF[BUY-08 Profile & Addresses]
  ORDER -. نزاع .-> DISP[ACT-011 OpenDispute]
```

`BUSINESS_BUYER`: نفس التنقل في MVP، وفروقاته (طلبات بالجملة/فوترة) — Q-12 (`Phase 2` محتمل).

## 4. البائع (Seller)

| النوع | الوجهات |
|---|---|
| التنقل الرئيسي | PUB-01 (متجر عام/معاينة)، منطقة بائع SEL-01 |
| الشريط الجانبي (Sidebar) — سطح مكتب | SEL-01 لوحة، SEL-02 تأهيل/حالة، SEL-03 المزارع، SEL-04 المتجر، SEL-05 منتجاتي، SEL-07 المخزون، SEL-08 الطلبات، SEL-09 الأرباح، SEL-10 التسوية |
| الهيدر | معاينة متجري PUB-05، تنبيهات طلبات، قائمة حساب (خروج ACT-003) |
| التنقل الجوال | قائمة إضافية من SEL-01 (قائمة روابط قابلة للطي)؛ الأولوية: SEL-01، SEL-08، SEL-05، SEL-09 |
| الخبز الفتاتي | SEL-01 > SEL-03/04/05/07/08/09/10؛ SEL-05 > SEL-06 |
| المسارات المحمية | SEL-* لبائع نشط؛ Pending → AUTH-03/SEL-02؛ BUY الخاصة بغيره وOPS/FIN/ADM → 403 |
| التحويل | بائع غير معتمد يطلب SEL-05/06 → AUTH-03 (J-15/J-16) |

```mermaid
flowchart LR
  ONB[SEL-02 Onboarding] -->|OPS اعتماد| D[SEL-01 Dashboard]
  D --> FARM[SEL-03 Farms]
  D --> STORE[SEL-04 Store]
  D --> PROD[SEL-05 My Products]
  PROD --> PE[SEL-06 Product Create/Edit]
  PE -. إرسال مراجعة .-> OPS3[OPS-03 اعتماد]
  PROD --> INV[SEL-07 Inventory]
  D --> SO[SEL-08 Seller Orders]
  SO --> EARN[SEL-09 Earnings]
  EARN --> SETTLE[SEL-10 Settlement]
  STORE --> PUB5[PUB-05 Public Store]
```

## 5. العمليات (Operations Admin)

| النوع | الوجهات |
|---|---|
| التنقل الرئيسي/الشريط | OPS-01، OPS-02 تحقق بائعين، OPS-03 إشراف منتجات، OPS-04 مراقبة طلبات، OPS-05 شكاوى/نزاعات |
| الهيدر | عدّادات انتظار، بحث طلب/منتج/بائع، حساب/خروج |
| التنقل الجوال | قائمة: OPS-01، OPS-02، OPS-03، OPS-04، OPS-05 (أولوية حسب العدادات) |
| الخبز الفتاتي | OPS-01 > أي قائمة انتظار |
| المسارات المحمية | OPS-* فقط؛ FIN/ADM → 403 (فصل واجبات J-11/J-24) |
| التحويل | لا دور Ops → 403 مشترك؛ غير مسجل → AUTH-02 |

```mermaid
flowchart LR
  D[OPS-01] --> V[OPS-02 Seller Verification]
  D --> M[OPS-03 Product Moderation]
  D --> O[OPS-04 Orders Monitoring]
  D --> C[OPS-05 Complaints/Disputes]
  C -. أثر مالي .-> FIN[FIN-03 Ledger]
```

## 6. المالية (Financial Admin)

| النوع | الوجهات |
|---|---|
| التنقل الرئيسي/الشريط | FIN-01، FIN-02 تحقق دفع، FIN-03 الدفتر، FIN-04 العمولات، FIN-05 التسويات، FIN-06 المطابقة والتقارير |
| الهيدر | عدّادات معلّقة، بحث مرجع دفع/طلب، حساب/خروج |
| التنقل الجوال | قائمة FIN-01..06 بأولوية FIN-02/FIN-05 |
| الخبز الفتاتي | FIN-01 > القائمة المعنية |
| المسارات المحمية | FIN-* فقط؛ OPS اعتماد دفع/تسوية → 403 |
| التحويل | غير Finance → 403 مشترك |

```mermaid
flowchart LR
  D[FIN-01] --> PV[FIN-02 Payment Verification]
  D --> LED[FIN-03 Ledger]
  D --> COM[FIN-04 Commissions]
  D --> SET[FIN-05 Settlements]
  D --> REC[FIN-06 Reconciliation & Reports]
  PV -->|Verified| LED
  SET -->|Executed| LED
```

## 7. مدير المنصة (Platform Admin)

| النوع | الوجهات |
|---|---|
| التنقل الرئيسي/الشريط | ADM-01 المستخدمون، ADM-02 الأدوار، ADM-03 التصنيفات، ADM-04 الإعدادات، ADM-05 التدقيق، ADM-06 التقارير |
| الهيدر | بحث مستخدم/سجل تدقيق، حساب/خروج |
| التنقل الجوال | قائمة ADM-01..06 |
| الخبز الفتاتي | ADM-01 > القسم المعني |
| المسارات المحمية | ADM-* فقط؛ الاعتماد المالي اليومي ليس مسار Platform (J-27) |
| التحويل | غير Platform → 403 مشترك |

```mermaid
flowchart LR
  D[ADM-01 Users] --> R[ADM-02 Roles & Permissions]
  D --> CAT[ADM-03 Categories]
  D --> SET[ADM-04 Settings]
  D --> AUD[ADM-05 Audit Logs]
  D --> REP[ADM-06 Reports]
  SET -. عمولة/مهل .-> FIN4[FIN-04]
```

## 8. خريطة المسارات الكلية (Route Guard Summary)

| بادئة المسار | الشاشات | الأدوار المسموحة | عند عدم الدخول | عند عدم الصلاحية |
|---|---|---|---|---|
| `/` وعام | PUB-01..06 | الكل | — | — |
| `/auth/*` | AUTH-01..04 | GUEST (01/02)، مسجل (03/04) | — | مسجل عند 01/02 → لوحة دوره |
| `/buyer/*` | BUY-01..08 | BUYER, BUSINESS_BUYER | AUTH-02 + returnUrl | 403 مشترك |
| `/seller/*` | SEL-01..10 | SELLER | AUTH-02 + returnUrl | 403 / AUTH-03 إن Pending |
| `/ops/*` | OPS-01..05 | OPERATIONS_ADMIN | AUTH-02 + returnUrl | 403 مشترك |
| `/finance/*` | FIN-01..06 | FINANCIAL_ADMIN | AUTH-02 + returnUrl | 403 مشترك |
| `/admin/*` | ADM-01..06 | PLATFORM_ADMIN | AUTH-02 + returnUrl | 403 مشترك |

> المسارات أعلاه أسماء منطقية (Logical Routes) لتوثيق الحماية؛ الصيغة الدقيقة للروابط تُحسم في Phase 1. **الحماية الحقيقية على الخادم (Server-Side Authorization) دائماً — إخفاء الروابط بالواجهة تحسين تجربة لا أمن.**
>
> **أسئلة مفتوحة مؤثرة في التنقل:** Q-01 (أزرار التوصيل في BUY-06/SEL-08)، Q-12 (روابط BUSINESS_BUYER الإضافية).

