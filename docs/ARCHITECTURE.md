# العمارة (Architecture) — Sudan Agricultural Marketplace

> **مرحلة:** Phase 0 — تصميم معماري، بدون كود. **نطاق MVP:** Dongola/Northern State أولاً (تفاصيل النطاق في [SYSTEM_OVERVIEW.md](SYSTEM_OVERVIEW.md)).
> **القرار الحاكم:** Modular Monolith + API-First — انظر [ADR-001](ADR/ADR-001-modular-monolith.md). **يُمنع** في MVP: microservices، Kubernetes (K8s)، event bus موزع.
> **وثائق مرتبطة:** [DATABASE_DESIGN.md](DATABASE_DESIGN.md) · [SECURITY_MODEL.md](SECURITY_MODEL.md) · [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md) · [ADR-002](ADR/ADR-002-inventory-locking.md) · [ADR-003](ADR/ADR-003-ledger-immutability.md) · [ADR-004](ADR/ADR-004-payment-verification-manual.md)

---

## 1. الأسلوب المعماري (Style)

| القرار | التفصيل |
|---|---|
| الأسلوب | **Modular Monolith** (تطبيق واحد، وحدات معزولة الحدود) — حدود الوحدات صارمة وقابلة للفصل مستقبلاً دون إعادة كتابة |
| واجهة البرمجة | **API-First**: واجهة REST موثقة (OpenAPI) أولاً، والواجهة الأمامية (Next.js) تستند إليها؛ الخلفية لا تقدّم صفحات HTML للمستخدم النهائي |
| الوحدات (Modules) | 20 وحدة مجال + وحدة shared — القسم 4 |
| التكامل بين الوحدات داخل العملية | استدعاءات مباشرة (in-process) عبر واجهات معلنة (public API) + أحداث داخلية (domain events)؛ **ممنوع** الوصول لجداول وحدة أخرى |
| الاتساق عبر الوحدات | Transactional Outbox (القسم 5): تغيير الحالة + حدث في معاملة DB واحدة، ثم تسليم غير متزامن |
| العمليات الخلفية | Background worker (داخل نفس النشر) لمعالجة الـ outbox والإشعارات والمهام الدورية |
| التخزين | PostgreSQL 17 + PostGIS كمصدر حقيقة وحيد (source of truth)؛ Redis للتخزين المؤقت/معدل الطلبات فقط — **ليس مصدر مخزون**؛ MinIO للملفات (الإيصالات/الصور) |
| النشر | Docker Compose على خادم واحد (أو أكثر لاحقاً) خلف Nginx؛ **لا Kubernetes في MVP** |

### 1.1 الطبقات الداخلية للوحدة (Module layering)

تُطبق الطبقات `api / application / domain / infrastructure` **فقط حيث يلزم** (وحدات غنية بالقواعد: orders, inventory, payments, ledger, commissions, settlements). الوحدات البسيطة (notifications لوحده، reviews) تجوز بطبقات أقل. داخل الوحدة الواحدة فقط — الطبقات ليست حدوداً بين الوحدات.

| الطبقة | المسؤولية | ملاحظات |
|---|---|---|
| api | HTTP controllers، التحقق من المدخلات (validation)، تحويل DTO | لا منطق أعمال؛ تفرض الصلاحيات الأولية (انظر [SECURITY_MODEL.md](SECURITY_MODEL.md)) |
| application | حالات الاستخدام (use cases)، تنسيق بين الـ aggregates، إدارة المعاملات (transactions) | تستدعي domain وتكتب outbox events |
| domain | الكيانات وقواعد الأعمال وحالات آلة الحالات (state machines) | نقية قدر الإمكان، لا تعرف HTTP ولا DB |
| infrastructure | JPA/Hibernate، PostGIS، Redis، MinIO adapters، عملاء خارجيون | التبديل دون لمس domain |

قاعدة: **الاعتماد للداخل** (infrastructure تعتمد على domain؛ domain لا يعتمد على infrastructure ولا api).

---

## 2. سياق النظام (System context)

```mermaid
flowchart TB
    subgraph ACTORS["الفاعلون (Roles)"]
        GUEST[GUEST<br/>زائر]
        BUYER[BUYER]
        BB[BUSINESS_BUYER]
        SELLER[SELLER]
        OPS[OPERATIONS_ADMIN]
        FIN[FINANCIAL_ADMIN]
        PADM[PLATFORM_ADMIN]
    end
    subgraph PLATFORM["المنصة — Modular Monolith (API-First)"]
        API["Nginx ← Next.js frontend<br/>(SSR/CSR, وجهات منفصلة حسب الدور)"]
        BACK["Spring Boot Backend<br/>20 وحدة + shared<br/>(القسم 4)"]
        WORKER["Background Worker<br/>Outbox / إشعارات / مهام دورية"]
        API --> BACK
        WORKER --> BACK
    end
    subgraph DATA["التخزين"]
        PG[("PostgreSQL 17 + PostGIS 3.5<br/>مصدر الحقيقة (Flyway)")]
        RD[("Redis 7.x<br/>Cache + Rate limiting فقط")]
        MO[("MinIO<br/>إيصالات + صور منتجات")]
    end
    BANK["بنك المشتري / تحويل بنكي<br/>خارجي يدوي — لا تكامل آلي"]
    BACK --> PG
    BACK --> RD
    BACK --> MO
    WORKER --> PG
    BUYER -. "رفع إيصال (receipt)" .-> MO
    BB -.-> PLATFORM
    GUEST -.-> PLATFORM
    SELLER -.-> PLATFORM
    OPS -.-> PLATFORM
    FIN -.-> PLATFORM
    PADM -.-> PLATFORM
    BANK -. "تحويل خارج المنصة" .-> BUYER
```

ملاحظة حاسمة: البنك والتحويل **خارج المنصة**. المنصة تستقبل نسخة الإيصال (receipt copy) فقط؛ الاعتماد بشري من FINANCIAL_ADMIN. لا توجد واجهات دفع آلية في MVP ([ADR-004](ADR/ADR-004-payment-verification-manual.md)).

---

## 3. مبادئ الحدود بين الوحدات (Module boundaries)

1. **ملكية البيانات (data ownership):** كل وحدة تملك جداولها. لا joins عبر وحدات، لا foreign keys عابرة للوحدات كقاعدة — بل معرّفات (IDs) منطقية + تحقق عبر API الوحدة المالكة أو أحداث.
2. **الواجهة العامة (public API):** لكل وحدة واجهة معلنة (application service) و/أو REST endpoints؛ ما عداها خاص (internal) ولا يُستورد.
3. **الأحداث (events):** الوحدات تتواصل أيضاً عبر أحداث نطاق (domain events) مثل `OrderPaid`, `InventoryReserved` تُنشر عبر الـ outbox وتُستهلك دون اقتران زمني (decoupled).
4. **الممنوعات الشائعة:** وحدة تعتمد على جداول أخرى؛ منطق مالي في وحدات غير مالية؛ تحقق صلاحيات داخل الواجهة الأمامية فقط؛ تخزين حالة حاسمة في Redis.
5. **التحقق المعماري:** في Phase 1 يُفرض ذلك آلياً بـ Spring Modulith (القسم 7) وبمراجعة كود.

---

## 4. الوحدات العشرون + shared

> للرموز: **Ownership** = جداولها الحصرية. **Allowed deps** = يجوز الاعتماد عليها عبر API/events. **Forbidden** = ما يُمنع تحديداً.

### 4.1 identity — الهوية

| البند | الوصف |
|---|---|
| المسؤولية | حسابات المستخدمين، التسجيل، تسجيل الدخول/الخروج، استعادة كلمة المرور، تعطيل/تفعيل الحساب |
| Ownership | `users`, بيانات الاعتماد المشتقة (credential hashes) — لا أدوار |
| Allowed | — (وحدة تأسيسية؛ لا تعتمد على وحدات مجال) |
| Forbidden | تخزين أدوار/صلاحيات (مكانها accesscontrol)؛ أي منطق بائع/طلب |
| Public API | `POST /auth/register`, `POST /auth/login`, `POST /auth/logout`, `POST /auth/password-reset/*`, `GET/PUT /me`, `GET /users/{id}` (مقيد بالصلاحية) |

### 4.2 accesscontrol — التحكم في الوصول

| البند | الوصف |
|---|---|
| المسؤولية | الأدوار السبعة (Roles)، الصلاحيات (permissions)، RBAC + تحقق ملكية الموارد (resource-level) بالتنسيق مع هوية المالك عبر الوحدات |
| Ownership | `roles`, `user_roles`, `permissions`, `role_permissions` |
| Allowed | identity (قراءة معرف المستخدم) |
| Forbidden | إصدار جلسات/رموز (identity/token issuer)؛ قرارات أعمال داخل وحدات أخرى |
| Public API | `GET /roles`, `POST/DELETE /users/{id}/roles`, واجهة تحقق داخلية `Authorizer.canAccess(userId, role, resource, ownerId)` |

### 4.3 sellers — البائعون

| البند | الوصف |
|---|---|
| المسؤولية | ملف البائع (seller profile)، حالة التوثيق (verification status)، ربط البائع بحسابه (identity user بصفة SELLER) |
| Ownership | `sellers` |
| Allowed | identity, accesscontrol |
| Forbidden | امتلاك منتجات/مخزون (products/inventory)؛ تعديل طلبات |
| Public API | `POST /sellers` (طلب انضمام/إنشاء بإشراف), `GET /sellers/{id}`, `PATCH /sellers/{id}` (المالك نفسه فقط), أحداث `SellerVerified/SellerSuspended` |

### 4.4 farms — المزارع

| البند | الوصف |
|---|---|
| المسؤولية | مزارع البائع: الاسم، الموقع (PostGIS point)، الوصف؛ ربط اختياري بالمنتجات لاحقاً |
| Ownership | `farms` (مع geometry) |
| Allowed | sellers |
| Forbidden | إدارة مخزون/أسعار؛ عرض مزرعة بائع آخر للتحرير (قراءة عامة لموقع المزرعة المعلنة فقط) |
| Public API | `POST/GET/PATCH/DELETE /sellers/{sellerId}/farms` (المالك فقط للكتابة), `GET /farms/{id}` |

### 4.5 stores — المتاجر

| البند | الوصف |
|---|---|
| المسؤولية | متجر البائع (store) على المنصة: الاسم، الشعار/الوصف، حالة النشر (published/suspended) |
| Ownership | `stores` |
| Allowed | sellers, farms (مرجع اختياري) |
| Forbidden | منتجات/مخزون؛ رؤية متاجر بائعين آخرين في لوحة البائع |
| Public API | `POST/GET/PATCH /sellers/{sellerId}/stores`, `GET /stores/{id}` (عام عند النشر), `POST /stores/{id}/publish|suspend` |

### 4.6 catalog — الكتالوج

| البند | الوصف |
|---|---|
| المسؤولية | فئات المنتجات (categories) وهيكليتها، سمات (attributes) الفئات، قوائم التصفح العامة. **لا** يملك المنتج نفسه |
| Ownership | `categories`, `category_attributes` |
| Allowed | — (تأسيسية؛ تُدار من PLATFORM_ADMIN/OPERATIONS_ADMIN) |
| Forbidden | أسعار/مخزون منتج بعينه؛ منتجات بائع بعينه |
| Public API | `GET /categories`, `GET /categories/tree`, إدارة فئات `POST/PATCH /admin/categories` |

### 4.7 products — المنتجات

| البند | الوصف |
|---|---|
| المسؤولية | منتج (product) البائع: الاسم، الوصف، الصور، الفئة، حالة النشر، السعر الأساسي/العروض المباشرة ؟، وحدات القياس (unit) |
| Ownership | `products`, `product_images` |
| Allowed | catalog, stores, sellers |
| Forbidden | مخزون (inventory)؛ تعديل منتج بائع آخر؛ تعديل سعر طلب مؤكد (order line مثبّتة snapshot) |
| Public API | `POST/GET/PATCH /stores/{storeId}/products`, `GET /products/{id}` (عام عند النشر), `POST /products/{id}/publish|unpublish` |

### 4.8 search — البحث

| البند | الوصف |
|---|---|
| المسؤولية | فهرس بحث قرائي (read model) للمنتجات المعلنة: نص حرّ، فلاتر فئة/سعر/بائع/موقع، ترتيب. MVP: PostgreSQL FTS/ILIKE + PostGIS؛ محرك خارجي لاحقاً إن لزم |
| Ownership | فهارس/عروض قرائية مشتقة (لا حقيقة) — تُبنى من أحداث products/inventory |
| Allowed | products, catalog, inventory (للتوافر)، stores |
| Forbidden | كتابة منتجات/مخزون؛ احتجاز حالة التوافر الحقيقية (مرجعها inventory) |
| Public API | `GET /search/products?q=&categoryId=&sellerId=&bbox=&sort=` |

### 4.9 cart — سلة التسوق

| البند | الوصف |
|---|---|
| المسؤولية | سلة BUYER/BUSINESS_BUYER (مؤقتة، pre-order): تجميع منتجات من بائعين متعددين، كميات، تقدير إجمالي قبل التأكيد. **لا تحجز مخزوناً** |
| Ownership | `carts`, `cart_items` |
| Allowed | products, sellers/stores (تجميع حسب البائع عند الدفع) |
| Forbidden | إنشاء طلبات نهائية (orders)؛ حجز مخزون (inventory)؛ دفع |
| Public API | `GET/POST /cart`, `POST /cart/items`, `PATCH/DELETE /cart/items/{id}`, `POST /cart/merge` ؟ للزائر بعد التسجيل — قرار implementation لاحق |

### 4.10 orders — الطلبات

| البند | الوصف |
|---|---|
| المسؤولية | **Parent Order** + **Seller Order** لكل بائع (child)، سطور الطلب المثبّتة (line snapshots: سعر/اسم لحظة التأكيد)، آلة حالات الطلب، تجميع حالة الأب من الأبناء. الوثيقة التفصيلية: ORDER_STATE_MACHINE.md (مخطط لها) |
| Ownership | `parent_orders`, `seller_orders`, `order_lines` |
| Allowed | cart, products/sellers/stores (بيانات مثبّتة snapshot), inventory (حجز/تحرير), payments (حالة التحقق), logistics |
| Forbidden | تنفيذ قيود مالية (ledger)؛ تحرير مخزون مباشر دون inventory API؛ عرض Seller Order لبائع آخر |
| Public API | `POST /orders` (من cart), `GET /orders/{parentId}` (المشتري المالك), `GET /seller-orders` (البائع: طلبه فقط), انتقالات حالة: `POST /seller-orders/{id}/confirm|prepare|ship|deliver|cancel` |

### 4.11 inventory — المخزون

| البند | الوصف |
|---|---|
| المسؤولية | مخزون كل منتج في متجر: available/reserved/committed ؟، حجز ذري (reserve)، تحرير (release)، خصم عند الإتمام (commit)، سجل حركات مخزون (stock movements). المرجع الحاكم: [ADR-002](ADR/ADR-002-inventory-locking.md) |
| Ownership | `inventory_items`, `inventory_reservations`, `stock_movements` |
| Allowed | products |
| Forbidden | أسعار/طلبات؛ تعديل مخزون بائع آخر؛ استخدام Redis كمصدر حقيقة للمخزون |
| Public API | داخلي أساساً: `reserve(itemId, qty, orderRef)`, `release(reservationId)`, `commit(reservationId)`؛ قراءة مالك: `GET /stores/{storeId}/inventory`, `POST /inventory/adjust` (البائع المالك أو OPERATIONS_ADMIN) |

### 4.12 payments — المدفوعات (تحقق يدوي)

| البند | الوصف |
|---|---|
| المسؤولية | تسجيل دفعة Parent Order: مبلغ مستحق، تعليمات تحويل، رفع إيصال (receipt إلى MinIO)، دورة مراجعة بشرية (pending → verified/rejected)، سبب الرفض. **لا** بوابات دفع، **لا** بطاقات، **لا** escrow |
| Ownership | `payments`, `payment_receipts` (مرجع ملف MinIO) |
| Allowed | orders, notifications |
| Forbidden | إصدار قيود ledger مباشرة (تتم عبر حدث بعد التحقق)؛ تأكيد دفع آلياً برفع الإيصال؛ تخزين بيانات بطاقة |
| Public API | `POST /orders/{parentId}/payments`, `POST /payments/{id}/receipts` (رفع), `GET /payments/{id}` (المالك/FINANCIAL_ADMIN), `POST /admin/payments/{id}/verify|reject` (FINANCIAL_ADMIN فقط) |

### 4.13 ledger — دفتر الأستاذ

| البند | الوصف |
|---|---|
| المسؤولية | قيود مزدوجة القيد (double-entry) غير قابلة للتعديل/الحذف: دفتر (accounts)، قيود (journal entries)، بنود (postings متوازنة debit=credit)، قيود عكسية (reversals). المرجع: [ADR-003](ADR/ADR-003-ledger-immutability.md) |
| Ownership | `ledger_accounts`, `journal_entries`, `journal_lines` |
| Allowed | — (يتلقى أوامر/أحداث من payments, orders, commissions, settlements عبر application services) |
| Forbidden | تعديل/حذف قيد منشأ؛ منطق طلبات/منتجات؛ كشف أرصدة لبائع آخر |
| Public API | داخلي: `post(entry)` (ذرّي ومتوازن), `reverse(entryId, reason)`؛ قراءة مقيدة: `GET /ledger/accounts/{ownerSellerId}/balance` (المالك/FINANCIAL_ADMIN/PLATFORM_ADMIN), تقارير مالية — FINANCIAL_ADMIN |

### 4.14 commissions — العمولات

| البند | الوصف |
|---|---|
| المسؤولية | قواعد عمولة المنصة (نسبة/ثابت؟ — قرار مفتوح Q-04)، حساب عمولة كل Seller Order مؤكد، إصدار قيد العمولة في ledger. **لا تمس أرصدة نقدية خارجياً** |
| Ownership | `commission_rules`, `commission_records` |
| Allowed | orders (للمبالغ المثبّتة), ledger, sellers |
| Forbidden | صرف مستحقات (settlements)؛ تعديل أسعار بائع |
| Public API | `GET /sellers/{id}/commissions` (المالك/مالي), إدارة قواعد: `POST/PATCH /admin/commission-rules` (FINANCIAL_ADMIN/PLATFORM_ADMIN) |

### 4.15 settlements — التسويات

| البند | الوصف |
|---|---|
| المسؤولية | تجميع مستحقات البائع بعد التسليم ناقص العمولة في دفعة تسوية (settlement batch)، دورة اعتماد مالي، توثيق الصرف اليدوي الخارجي (مرجع/إيصال صرف). الدورة والحد الأدنى: قرار مفتوح Q-06 |
| Ownership | `settlements`, `settlement_lines` |
| Allowed | orders, commissions, ledger, sellers |
| Forbidden | تنفيذ تحويل بنكي آلي؛ صرف دون اعتماد FINANCIAL_ADMIN؛ تعديل قيود ledger |
| Public API | `GET /sellers/{id}/settlements` (المالك), `POST /admin/settlements` (إنشاء), `POST /admin/settlements/{id}/approve|mark-paid` (FINANCIAL_ADMIN) |

### 4.16 logistics — اللوجستيات

| البند | الوصف |
|---|---|
| المسؤولية | في MVP: سجل شحن يدوي/تنسيق خارجي مرتبط بـ Seller Order: ناقل/سائق (نصي)، مرجع شحنة، تحديثات حالة، ملاحظات تسليم. آلية تأكيد التسليم: قرار مفتوح Q-14. مناطق/خرائط جغرافية بـ PostGIS لاحقاً |
| Ownership | `shipments`, `shipment_events` |
| Allowed | orders |
| Forbidden | فوترة دفع للمشتري (إن ظهرت رسوم شحن ففي orders/cart snapshot)؛ تتبع GPS لحظي في MVP |
| Public API | `POST /seller-orders/{id}/shipment`, `PATCH /shipments/{id}/status`, `GET /shipments/{id}` (أطراف الطلب) |

### 4.17 notifications — الإشعارات

| البند | الوصف |
|---|---|
| المسؤولية | إشعارات داخل المنصة (in-app) وبريد (email) عند أحداث رئيسية: تأكيد طلب، طلب إيصال، اعتماد/رفض دفع، شحن، تسليم، تسوية. القنوات الإضافية (SMS/واتساب): قرار لاحق |
| Ownership | `notifications` |
| Allowed | أحداث الوحدات الأخرى عبر outbox (لا استدعاءات متزامنة من orders/payments) |
| Forbidden | قرارات أعمال؛ إرسال دون حدث موثق؛ كشف محتوى لغير المُخاطب |
| Public API | `GET /notifications/me`, `PATCH /notifications/{id}/read` |

### 4.18 reviews — التقييمات

| البند | الوصف |
|---|---|
| المسؤولية | تقييم مشترٍ (نجوم + تعليق) لبائع/منتج بعد تسليم مؤكد. منع التقييمات المزيفة (تربط بـ Seller Order مسلَّم) |
| Ownership | `reviews` |
| Allowed | orders (للتحقق من التسليم والملكية) |
| Forbidden | تقييم دون شراء مسلَّم؛ تعديل تقييم بائع آخر؛ أثر آلي على عمولات |
| Public API | `POST /reviews` (مشتري الطلب المسلَّم فقط), `GET /products/{id}/reviews`, `GET /stores/{id}/reviews` |

### 4.19 administration — الإدارة

| البند | الوصف |
|---|---|
| المسؤولية | لوحات/واجهات المشرفين: تجميع read models وتشغيلات عبر واجهات الوحدات الأخرى (لا تملك جداول مجال). العمليات (OPERATIONS_ADMIN) والمالية (FINANCIAL_ADMIN) والمنصة (PLATFORM_ADMIN) — فصل صلاحيات صارم |
| Ownership | بلا جداول خاصة (تكوين لوحة اختياري `admin_configs` ؟) |
| Allowed | كل الوحدات عبر public APIs فقط |
| Forbidden | تجاوز واجهات الوحدات لكتابة جداولها؛ منح FINANCIAL_ADMIN صلاحيات تشغيلية والعكس |
| Public API | `GET /admin/dashboard/*`, إجراءات مشرفين عبر endpoints الوحدات المالكة مع الأدوار المناسبة |

### 4.20 audit — التدقيق

| البند | الوصف |
|---|---|
| المسؤولية | سجل تدقيق (audit trail) غير قابل للتعديل لكل إجراء حساس (hardening الهوية، أدوار، اعتماد دفع، قيود، تسويات، انتقالات طلبات، رفع/تنزيل إيصالات). انظر [SECURITY_MODEL.md](SECURITY_MODEL.md) |
| Ownership | `audit_logs` (append-only) |
| Allowed | أحداث كل الوحدات عبر outbox/interceptor موحد |
| Forbidden | تعديل/حذف سجلات؛ استخدام التدقيق كبديل عن ledger |
| Public API | قراءة فقط: `GET /admin/audit-logs` (PLATFORM_ADMIN، وFINANCIAL_ADMIN لنطاقه المالي ؟) |

### 4.21 shared — المشتركة

| البند | الوصف |
|---|---|
| المسؤولية | عناصر عابرة بلا منطق مجال: معرّفات (UUID)، أنواع أموال (Money)، أخطاء موحدة (error model)، تنسيق (pagination)، إعدادات، أدوات رفع ملفات، Transactional Outbox infrastructure، PostGIS types |
| Ownership | جداول بنية تحتية فقط (`outbox_events` في [DATABASE_DESIGN.md](DATABASE_DESIGN.md)) |
| Allowed | — (لا تعتمد على وحدات مجال) |
| Forbidden | أي قواعد أعمال خاصة بوحدة |
| Public API | مكتبات داخلية؛ endpoints بنيوي عند الحاجة (health) |

---

## 5. الاعتمادية والاتساق (Dependency & consistency)

### 5.1 خريطة الاعتمادية الاتجاهية

```mermaid
flowchart TD
    ID[identity] --> AC[accesscontrol]
    AC --> SEL[sellers]
    SEL --> FRM[farms]
    SEL --> STO[stores]
    CAT[catalog] --> PROD[products]
    STO --> PROD
    PROD --> SEARCH[search]
    PROD --> CART[cart]
    STO --> CART
    CART --> ORD[orders]
    PROD --> ORD
    ORD --> INV[inventory]
    ORD --> PAY[payments]
    PAY --> LED[ledger]
    ORD --> COM[commissions]
    COM --> LED
    LED --> SET[settlements]
    COM --> SET
    ORD --> LOG[logistics]
    PROD --> REV[reviews]
    ORD --> REV
    ORD -. "events عبر Outbox" .-> NOTIF[notifications]
    PAY -. "events" .-> NOTIF
    ADMIN[administration] -. "قراءة/تشغيل عبر APIs" .-> ORD
    ADMIN -.-> PAY
    SHARED[shared] -. "بنية تحتية" .-> ID
    AUD[audit] -. "append-only" .-> LED
```

### 5.2 قواعد الاتساق

| السيناريو | الآلية |
|---|---|
| تأكيد طلب + حجز مخزون (import عبر وحدات) | معاملة DB واحدة داخل orders/inventory في نفس العملية (modular monolith) مع قفل [ADR-002](ADR/ADR-002-inventory-locking.md)؛ حدث `InventoryReserved` في outbox بنفس المعاملة |
| اعتماد دفع → قيود ledger + إشعار بائع | FINANCIAL_ADMIN يعتمد: كتابة قيود ledger + حدث `PaymentVerified` في معاملة واحدة؛ worker يرسل الإشعار لاحقاً (at-least-once مع idempotency) |
| فشل إرسال إشعار/بريد | لا يrollback العملية؛ تُعاد المحاولة من الـ worker (dead-letter بعد محاولات — قرار Phase 1) |
| فهرس بحث | يُبنى من أحداث products/inventory؛ تأخر مقبول (eventual) ولا يؤثر على المخزون |
| منع التكرار | مفتاح idempotency (idempotency key) لكل عملية كتابة حساسة ودفع/تأكيد — انظر [DATABASE_DESIGN.md](DATABASE_DESIGN.md) |

### 5.3 Transactional Outbox + Background Worker

```mermaid
sequenceDiagram
    participant A as Application (وحدة)
    participant DB as PostgreSQL
    participant W as Background Worker
    participant C as Consumers (وحدات أخرى)
    A->>DB: BEGIN; تغيير حالة + INSERT outbox_event; COMMIT
    W->>DB: SELECT ... FOR UPDATE SKIP LOCKED (دفعات)
    W->>C: تسليم الحدث (handler idempotent)
    C-->>W: ack → mark published
    Note over W: عند الفشل: إعادة محاولة مع backoff؛ لا فقدان حدث
```

- الـ **outbox** يضمن أنه لا حدث مفقود بين «تغيّرت الحالة» و«نُشر الحدث» (ذري DB-wise).
- **الـ worker** جزء من نفس حاوية التطبيق في MVP (جدولة داخلية)؛ قابل للفصل لعملية مستقلة لاحقاً دون تغيير العقود.

---

## 6. طوبولوجيا النشر المنطقية (Deployment topology — Logical)

```mermaid
flowchart LR
    subgraph CLIENT["العملاء"]
        WEB["متصفح — Next.js<br/>GUEST/BUYER/SELLER/ADMIN"]
    end
    subgraph EDGE["الحافة"]
        NGINX["Nginx<br/>TLS termination + reverse proxy<br/>+ rate limiting أولي"]
    end
    subgraph APP["طبقة التطبيق (حاوية واحدة MVP)"]
        FE["Next.js 16 (Node 22 LTS)<br/>React 19"]
        BE["Spring Boot Backend<br/>Modular Monolith + Worker<br/>(أمام API-First)"]
    end
    subgraph STORE["التخزين"]
        PG[("PostgreSQL 17<br/>+ PostGIS 3.5")]
        RD[("Redis 7.x<br/>cache/rate-limit")]
        MO[("MinIO<br/>S3-compatible")]
    end
    WEB --> NGINX --> FE
    FE -->|"REST/JSON (OpenAPI)"| BE
    BE --> PG
    BE --> RD
    BE --> MO
```

| الطبقة | التقنية (Phase 0) | ملاحظة |
|---|---|---|
| الحافة | Nginx | إنهاء TLS، حد طلبات أولي (انظر [SECURITY_MODEL.md](SECURITY_MODEL.md)) |
| الواجهة | Next.js 16.x + Node 22 LTS، React 19.x | إخفاء عناصر الواجهة ≠ أمن؛ التحقق خادمياً دائماً |
| الخلفية | Spring Boot (Java 25 LTS مخطط، بديل 21 LTS — انظر [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md)) | Modular Monolith واحد؛ worker داخلي |
| البيانات | PostgreSQL 17 + PostGIS 3.5، Redis 7.x، MinIO | PostgreSQL مصدر الحقيقة؛ Redis اختياري الأداء |
| التشغيل | Docker Compose | **لا Kubernetes في MVP** |

> البيئات (environments dev/staging/prod) وفصل الأسرار: [SECURITY_MODEL.md](SECURITY_MODEL.md).

---

## 7. تقييم Spring Modulith (Evaluation note)

**الخلاصة: مُوصى به مع تحفظات مرحلية — قرار Phase 1 (لا يُعدّ اعتماداً نهائياً الآن).**

| الجانب | التقييم |
|---|---|
| الفائدة | فرض الحدود بين الوحدات برمجياً (package/module checks)، منع الاعتماديات المحظورة مبكراً؛ دعم مفاهيم: Modulith events/outbox، application modules كوحدات قابلة للاختبار |
| التوافق | ينسجم مع Modular Monolith + Spring Boot؛ طبقة فرض لا إعادة كتابة |
| المخاطر | نضج/أفضلية إصدارات مقابل Spring Boot 4.1.x المخطط — يحتاج smoke verification في Phase 1 (انظر [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md))؛ تعلُّم الفريق |
| البديل المقبول | حزم جافا صارمة (package-private) + اختبارات معمارية (ArchUnit) كحد أدنى حتى لو تأجل Modulith |
| شرط الاعتماد | اجتياز فحص: بناء تطبيق مرجعي صغير بوحدتين + Modulith checks + outbox على الإصدارات المثبتة، قبل الالتزام ببقية الوحدات |

> لا يُكتب في Phase 0 أي إعداد Modulith؛ هذه مذكرة تقييم فقط.

---

## 8. تقسيم مرحلي للتنفيذ (مرجع Phase 1)

| الموجة | الوحدات | الاعتماد |
|---|---|---|
| أساس | shared, identity, accesscontrol, audit, catalog | لا شيء |
| بائعون ومنتجات | sellers, farms, stores, products, search | أساس |
| شراء | cart, orders, inventory | أعلاه |
| مالية | payments, ledger, commissions, settlements | orders, inventory |
| مكملة | logistics, notifications, reviews, administration | أعلاه |

> ترتيب نهائي وحزم العمل (work packages) أدق في خطة Phase 1؛ لا يُستنتج منه التزام كودي الآن.

**روابط:** [DATABASE_DESIGN.md](DATABASE_DESIGN.md) (ملكية البيانات والتفاصيل) · [SECURITY_MODEL.md](SECURITY_MODEL.md) (RBAC وعزل البائع) · [ADR-001](ADR/ADR-001-modular-monolith.md) (قرار الأسلوب) · [SYSTEM_OVERVIEW.md](SYSTEM_OVERVIEW.md) (النطاق والقرارات المفتوحة Q-xx)
