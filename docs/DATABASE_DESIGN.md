# تصميم قاعدة البيانات (Logical Data Model) — Sudan Agricultural Marketplace

> **مرحلة:** Phase 0 — نموذج بيانات منطقي فقط (**ليس** كود ترحيل SQL (migration code)).
> **مصدر الحقيقة:** PostgreSQL 17 + PostGIS 3.5.x، إدارة المخطط بـ Flyway (Boot-managed) — التفاصيل في [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md).
> **الملكية:** كل وحدة تملك جداولها — انظر [ARCHITECTURE.md](ARCHITECTURE.md). لا مفاتيح أجنبية (FK) عابرة للوحدات كقاعدة؛ FK داخل الوحدة فقط، وعبر الوحدات معرّفات منطقية + تحقق تطبيقي.
> **وثائق مرتبطة:** [ARCHITECTURE.md](ARCHITECTURE.md) · [SECURITY_MODEL.md](SECURITY_MODEL.md) · [ADR-002](ADR/ADR-002-inventory-locking.md) · [ADR-003](ADR/ADR-003-ledger-immutability.md) · [SYSTEM_OVERVIEW.md](SYSTEM_OVERVIEW.md)

---

## 1. مبادئ عامة

| المبدأ | القرار |
|---|---|
| المعرّفات الأساسية (PK) | UUID (`uuid`) لكل كيان، يُولَّد تطبيقياً (أو `gen_random_uuid()` كاحتياطي) — مناسب للأنظمة الموزعة مستقبلاً وللـ idempotency |
| المفاتيح الأجنبية (FK) | داخل الوحدة فقط + فهارس عليها. عبر الوحدات: نوع `uuid` منطقي بلا قيد FK في DB (يفرضه التطبيق + أحداث) لتجنب اقتران مخططي — استثناءات موثقة فقط عند حاجة اتساق قوية |
| التفرد (unique) | قيود unique على: البريد (email lower)، SKU بائع؟، مرجع إيصال؟، مفتاح idempotency، رمز حدث outbox — انظر الجداول |
| الفحوصات (check) | قيود CHECK لعدم السلبية (non-negative) على الكميات والمبالغ، ونطاقات الحالات، وتوازن القيود عبر تطبيق + فحص |
| الفهارس (indexes) | B-tree افتراضي؛ GIST لـ PostGIS geometry؛ فهارس جزئية (partial) للصفوف النشطة؛ فهارس تركيبية على (owner_id, created_at) لاستعلامات العزل والتدقيق |
| الأموال (money) | مبالغ صحيحة (minor units) أو `numeric(19,4)` صريح بعملة ISO (`currency char(3)`) — **قرار Phase 1**؛ ممنوع float لمال |
| الزمن | `timestamptz` دائماً؛ أعمدة audit أدناه |
| الحذف | Soft delete (`deleted_at`) للكيانات التشغيلية حيث يلزم (منتج، بائع)؛ **ممنوع** الحذف الفيزيائي لقيود ledger وسجلات audit |

### 1.1 أعمدة التدقيق (Audit columns) — لكل جدول تشغيلي

| العمود | النوع | الغرض |
|---|---|---|
| `id` | uuid PK | المعرّف |
| `created_at` / `created_by` | timestamptz / uuid | منشئ وسجل الإنشاء |
| `updated_at` / `updated_by` | timestamptz / uuid | آخر تعديل |
| `version` | bigint | قفل تفاؤلي (optimistic locking) حيث يُذكر — القسم 8 |
| `deleted_at` | timestamptz nullable | Soft delete (إن طُبق على الجدول) |

جداول append-only (ledger, audit_logs, outbox, stock_movements, payments receipts تاريخياً) لا تُعدَّل ولا تُحذف؛ `updated_*` غير لازم أو للربط بالحالة فقط كما هو محدد.

---

## 2. الكيانات حسب الوحدة (Entities per module)

> الأعمدة المذكورة «مفاتيح» (key columns) لا قائمة كاملة. الأسماء إرشادية للمنطق (Phase 0)، وتُثبت نهائياً في Phase 1 مع Flyway.

### 2.1 identity / accesscontrol / sellers / farms / stores

| الوحدة | الكيان (جدول مقترح) | مفاتيح وقيود جوهرية |
|---|---|---|
| identity | `users` | PK id؛ `email` unique (lower)؛ `password_hash`؛ `status` (active/disabled/pending)؛ audit cols |
| accesscontrol | `roles` | PK id؛ `code` unique (القيم السبع الرسمية فقط) |
| | `user_roles` | PK مركب (user_id, role_id)؛ FK→users/roles داخلياً |
| | `permissions` / `role_permissions` | `code` unique؛ ربط دور↔صلاحية |
| sellers | `sellers` | PK id؛ `user_id` unique (حساب البائع)؛ `verification_status` (pending/verified/suspended/rejected)؛ FK منطقي لidentity |
| farms | `farms` | PK id؛ `seller_id` (منطقي)؛ `location geometry(Point,4326)` nullable في MVP؛ فهرس GIST |
| stores | `stores` | PK id؛ `seller_id` (منطقي)؛ `status` (draft/published/suspended)؛ unique (seller_id, slug) ؟ |
| shared | `outbox_events` | القسم 7 |

### 2.2 catalog / products / search

| الوحدة | الكيان | مفاتيح وقيود |
|---|---|---|
| catalog | `categories` | PK id؛ `parent_id` FK ذاتي؛ `slug` unique ضمن الأب ؟؛ `path`/`depth` للشجرة |
| | `category_attributes` | PK (category_id, attribute_code) |
| products | `products` | PK id؛ `store_id` منطقي؛ `seller_id` منطقي (للعزل السريع)؛ `category_id` منطقي؛ `status` (draft/published/unpublished/archived)؛ `price_amount`+`currency`؛ CHECK price ≥ 0 |
| | `product_images` | PK id؛ `product_id` FK؛ `object_key` MinIO؛ ترتيب |
| search | (read models / views) | لا جداول حقيقة؛ فهارس FTS/PostGIS مشتقة — انظر [ARCHITECTURE.md](ARCHITECTURE.md) |

### 2.3 cart / orders

| الوحدة | الكيان | مفاتيح وقيود |
|---|---|---|
| cart | `carts` | PK id؛ `buyer_user_id` unique نشط واحد ؟؛ `status` |
| | `cart_items` | PK id؛ `cart_id` FK؛ (product_id منطقي)؛ CHECK qty > 0 |
| orders | `parent_orders` | PK id؛ `buyer_user_id`؛ `status` مشتقة (القسم 8.2)؛ `currency`؛ `total_amount` مثبّت؛ `idempotency_key` unique للمشتري |
| | `seller_orders` | PK id؛ `parent_order_id` FK داخلي؛ `seller_id`+`store_id` منطقيان؛ `status` مستقلة؛ `idempotency_key` unique ضمن الأب |
| | `order_lines` | PK id؛ `seller_order_id` FK؛ snapshot: `product_id`, `product_name`, `unit_price`, `qty`؛ CHECK qty>0, unit_price≥0 |

> آلة حالات الطلب (ORDER_STATE_MACHINE.md — مخطط لها) تحدّد قيم `status` والانتقالات المسموحة؛ هنا تُذكر حقول التتبع فقط.

### 2.4 inventory

| الكيان | مفاتيح وقيود |
|---|---|
| `inventory_items` | PK id؛ (store_id, product_id) unique؛ `available_qty`, `reserved_qty` CHECK ≥ 0؛ قاعدة: لا تأكيد كمية > available |
| `inventory_reservations` | PK id؛ `inventory_item_id` FK؛ `seller_order_id` منطقي؛ `qty` CHECK>0؛ `status` (held/released/committed/expired)؛ `expires_at`؛ `idempotency_key` unique |
| `stock_movements` | PK id؛ `inventory_item_id` FK؛ `delta`؛ `reason` (reserve/release/commit/adjust/expire)؛ مرجع (طلب/معرف)؛ append-only تاريخياً |

- **available** = القابل للحجز الآن. **reserved** = محجوز لطلبات بانتظار إتمام. التفاصيل وقواعد القفل: [ADR-002](ADR/ADR-002-inventory-locking.md).

### 2.5 payments / ledger / commissions / settlements

| الوحدة | الكيان | مفاتيح وقيود |
|---|---|---|
| payments | `payments` | PK id؛ `parent_order_id` منطقي؛ `amount`+`currency` CHECK>0؛ `status` (awaiting_receipt/pending_review/verified/rejected/partial؟)؛ `idempotency_key` unique |
| | `payment_receipts` | PK id؛ `payment_id` FK؛ `object_key` MinIO (يُمنع تضمين الملف في DB)؛ `uploaded_by/at`؛ `reviewed_by/at`؛ `rejection_reason` |
| ledger | `ledger_accounts` | PK id؛ `owner_type` (platform/seller/…)؛ `owner_id` منطقي؛ `currency`؛ unique (owner_type, owner_id, currency, account_code) |
| | `journal_entries` | PK id؛ `entry_date`؛ `description`؛ `source_type`+`source_id` (مرجع منطقي: payment/order/settlement)؛ `reversal_of_id` nullable self-FK؛ `idempotency_key` unique؛ **append-only** |
| | `journal_lines` | PK id؛ `journal_entry_id` FK؛ `account_id` FK؛ `debit_amount`/`credit_amount` CHECK ≥0، أحدهما فقط غير صفري؛ مجموع entry متوازن (=) يُفحص تطبيقياً ومعاملة |
| commissions | `commission_rules` | PK id؛ `seller_id` nullable (افتراضي منصة)؛ `rate`/`fixed` ؟ — قرار مفتوح Q-04؛ `effective_from/to` |
| | `commission_records` | PK id؛ `seller_order_id` منطقي unique (عمولة واحدة لكل طلب بائع مؤكد)؛ `amount`؛ `journal_entry_id` منطقي |
| settlements | `settlements` | PK id؛ `seller_id` منطقي؛ `period` ؟؛ `gross_amount`, `commission_amount`, `net_amount` CHECK ≥0 و net = gross − commission؛ `status` (draft/pending_approval/approved/paid/rejected)؛ `paid_reference` (مرجع صرف خارجي)؛ `idempotency_key` unique |
| | `settlement_lines` | PK id؛ `settlement_id` FK؛ `seller_order_id` منطقي؛ `amount` |

### 2.6 logistics / notifications / reviews / administration / audit

| الوحدة | الكيان | مفاتيح وقيود |
|---|---|---|
| logistics | `shipments` | PK id؛ `seller_order_id` منطقي unique (شحنة واحدة في MVP)؛ `carrier_name` نصي؛ `tracking_ref` ؟؛ `status` |
| | `shipment_events` | PK id؛ `shipment_id` FK؛ `event_at`، `note` — append-only |
| notifications | `notifications` | PK id؛ `user_id` منطقي؛ `type`؛ `payload` jsonb؛ `read_at` nullable |
| reviews | `reviews` | PK id؛ `seller_order_id` منطقي unique (تقييم واحد لكل طلب مسلَّم)؛ `buyer_user_id`؛ `rating` CHECK 1..5؛ `comment` |
| administration | (لا جداول مجال) | read models فقط — انظر [ARCHITECTURE.md](ARCHITECTURE.md) |
| audit | `audit_logs` | PK id؛ `actor_user_id`؛ `action`؛ `entity_type`+`entity_id`؛ `before`/`after` jsonb (دون أسرار)؛ `created_at` فقط — append-only |

---

## 3. استراتيجية PostGIS (Hibernate Spatial)

| البند | القرار |
|---|---|
| التفعيل | PostgreSQL ≠ PostGIS: الامتداد `postgis` يُفعَّل بـ Flyway في البيئات كلها (حتى لو geometry فارغة في MVP المبكر) لتثبيت النوع |
| الحقول | `farms.location geometry(Point, 4326)`؛ لاحقاً مناطق توصيل `geometry(Polygon,4326)` ومواقع متاجر ؟ |
| Hibernate Spatial | استخدام `org.hibernate.spatial` / Boot-managed Hibernate Spatial للأعمدة الهندسية (JTS `Point`/`Geometry`) — لا SQL يدوي خارج infrastructure؛ الاعتماد عبر Hibernate managed بـ Spring Boot |
| الفهارس | GIST على كل عمود geometry مع الفهارس الجغرافية؛ فهارس تركيبية (store/status) كلاسيكية منفصلة |
| الاستعلامات | بحث داخل نطاق (bbox / ST_DWithin) عبر search المشتق؛ **غير** قاعدة لتوافر المخزون أو الطلبات في MVP |
| دقة الإحداثيات | SRID 4326 (WGS84) موحد؛ التحقق من صلاحية الهندسة CHECK `ST_IsValid` |
| الصورة (Docker) | صورة `postgis/postgis:17-3.5` (أو أحدث 3.5.x مثبتة Phase 1) — انظر [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md) |

لا تُخزَّن إحداثيات كنصوص (lat/lng منفصلتين) كبديل عن geometry؛ نوع geometry هو الحقيقة المكانية.

---

## 4. أعمدة المخزون (Inventory columns) — تفصيل

| العمود | المعنى | القيد |
|---|---|---|
| `available_qty` | كمية قابلة للحجز الآن | `CHECK (available_qty >= 0)`، int |
| `reserved_qty` | كمية محجوزة لطلبات نشطة | `CHECK (reserved_qty >= 0)` |
| `version` | قفل تفاؤلي (حيث يُطبق) | انظر القسم 8 |
| `updated_at/by` | آخر حركة | audit cols |

قواعد الانتقال (تُنفذ داخل معاملة قفل): حجز reservation: `available -= qty; reserved += qty`. تحرير release/expire: العكس. Commit عند الشحن/التسليم المؤكد: `reserved -= qty` (والكمية تُستهلك؛ لا تعود available). كل انتقال يُسجل في `stock_movements` بنفس المعاملة. **Redis ليس مصدراً لهذه الأعمدة إطلاقاً.**

---

## 5. عدم قابلية دفتر الأستاذ للتعديل (Ledger immutability)

- جداول `journal_entries` و `journal_lines`: **append-only** — ممنوع UPDATE/DELETE تطبيقياً؛ يُفرض إضافياً بأذونات DB (أدوار تطبيق بلا UPDATE/DELETE على هذه الجداول) في Phase 1 — قرار تنفيذ.
- التصحيح الوحيد: **قيد عكسي (reversal)** يشير بـ `reversal_of_id` إلى الأصلي، ببنود معكوسة بنفس المبالغ؛ الأصلي يبقى قائماً.
- التوازن: مجموع debit لبنود القيد = مجموع credit؛ يُتحقق عند الإنشاء داخل معاملة واحدة (لا يُكتب قيد جزئي).
- الأرصدة مشتقة (derived من البنود أو عروضَ)؛ ممنوع تعديل رصيد مخزن كحقيقة منفصلة.
- المرجع الكامل: [ADR-003](ADR/ADR-003-ledger-immutability.md).

---

## 6. مفاتيح عدم التكرار (Idempotency keys)

| المكان | القاعدة |
|---|---|
| إنشاء طلب (Parent Order) | عميل يرسل `Idempotency-Key`؛ unique (buyer_user_id, idempotency_key)؛ إعادة نفس الطلب تُرجع الأصلي |
| دفعات/حجوزات/قيود | unique على المفتاح مع نوع المصدر؛ أي إعادة إرسال آمنة (safe retry) |
| مصرفو أحداث الـ outbox | معرّف الحدث (event_id) فريد؛ المعالج idempotent (معالجة مكررة = بلا أثر) |
| رفع إيصالات/اعتماد دفع | مفتاح على عملية الاعتماد؛ الاعتماد الثاني لا يُنشئ قيوداً ثانية |
| TTL الاحتفاظ بالمفاتيح | بعد الإتمام يُحتفظ زمناً كافياً للتدقيق/إعادة المحاولة — مدة محددة Phase 1 |

## 7. جدول الـ Outbox (Outbox table)

| العمود | النوع / ملاحظة |
|---|---|
| `id` / `event_id` | uuid PK / uuid unique (معرّف الحدث المنطقي) |
| `aggregate_type` / `aggregate_id` | نوع الكيان المصدر ومعرفه |
| `event_type` | مثل `PaymentVerified`, `InventoryReserved` |
| `payload` | jsonb — بيانات الحدث (بلا أسرار ولا PII زائدة) |
| `created_at` | زمن الكتابة في نفس معاملة تغيير الحالة |
| `published_at` / `attempts` / `last_error` | حالة التسليم من worker؛ `published_at IS NULL` يعني غير مُسلَّم بعد |
| `idempotency_key` | unique اختياري لمنع نشر مكرر لنفس المنطق |

عدا ذلك، فهارس: جزئي على غير المنشورة مرتبة بـ `created_at` — يصفّيه الـ worker بـ `FOR UPDATE SKIP LOCKED`. انظر [ARCHITECTURE.md](ARCHITECTURE.md) §5.3.

---

## 8. قرارات القفل (Locking decisions)

| الحالة | الآلية | المبرر |
|---|---|---|
| **حجز/تحرير مخزون** | **Pessimistic row lock** (`SELECT ... FOR UPDATE`) داخل معاملة DB واحدة قصيرة على صف `inventory_items` — انظر [ADR-002](ADR/ADR-002-inventory-locking.md) | منع overselling تحت تزامن مرتفع؛ Redis ليس مصدر الحقيقة أبداً |
| تعديل منتج/متجر/ملف بائع (صف واحد، تزامن منخفض) | Optimistic (`version` @Version) مع إعادة محاولة عند تعارض | تزامن قليل؛ تجربة مستخدم أفضل |
| حالات طلب/دفع (انتقالات آلة الحالات) | Optimistic على `version` + قيود انتقال مسموح في التطبيق؛ lock تشاؤمي فقط عند تسلسل حرج (اعتماد دفع) Phase 1 عند اللزوم | منع انتقالات مزدوجة متنازع عليها |
| قيود ledger | لا قفل تفاؤلي على القيد (append-only)؛ منع التكرار بـ idempotency unique + فحص التوازن داخل المعاملة | عدم القابلية للتعديل نفسها تمنع تعارض التعديل |
| قراءات بحث/كتالوج | بلا أقفال؛ عزل READ COMMITTED افتراضي | أداء |

قواعد عامة: معاملات قصيرة، ممنوع I/O خارجي (MinIO/بريد) داخل معاملة قفل صف؛ الترتيب الثابت لقفل صفوف متعددة لتجنب الجمود (deadlocks).

### 8.1 حالة الأب المشتقة (Parent status)
`parent_orders.status` لا تُحرَّر يدوياً؛ تُحسب من حالات `seller_orders` وفق قواعد ORDER_STATE_MACHINE.md (مخطط لها) وتُحدَّث في نفس معاملات انتقالات الأبناء.

---

## 9. استراتيجية Flyway (Migration strategy)

| البند | القرار |
|---|---|
| الأداة | Flyway مدارة بـ Spring Boot (Boot-managed) — انظر [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md) |
| الوضع | ترحيلات (migrations) مرقمة متسلسلة (V1__, V2__, …) تُطبق عند بدء التطبيق/pipeline؛ **Hibernate `ddl-auto=update` ممنوع في الإنتاج (prod) منعاً باتاً** (وفي staging/prod فقط `validate` أو بلا توليد مخطط) |
| قاعدة التطوير المحلية | إنشاء المخطط حصراً من Flyway أيضاً (حتى لا تتباعد البيئات)؛ أي توليد تجريبي محلي لا يُعتمد |
| المحتوى | DDL + بذور ثابتة (reference data: الأدوار السبع، فئات أولية إن وجدت) في ترحيلات منفصلة واضحة؛ ممنوع بيانات حقيقية |
| التوسعات | تفعيل PostGIS/pgcrypto في ترحيل مبكر؛ ترميز الملفات UTF-8 |
| التراجع (rollback) | لا undo تلقائي للترحيلات المطبقة في prod؛ الإصلاح بترحيل أمامي (forward-fix) جديد — سياسة Phase 1 |
| التسمية | `V<seq>__<snake_case>.sql`؛ بلا تعديل ملف مطبق إطلاقاً |

> بناءً على ذلك، هذه الوثيقة منطقية فقط؛ أي SQL يُكتب في Phase 1 تحت Flyway بعد اعتماد هذا التصميم.

---

## 10. مخطط العلاقات (ERD — كيانات جوهرية فقط)

```mermaid
erDiagram
    users ||--o{ user_roles : "has"
    roles ||--o{ user_roles : "granted"
    users ||--o| sellers : "is-a (SELLER)"
    sellers ||--o{ farms : "owns"
    sellers ||--o{ stores : "owns"
    stores ||--o{ products : "lists"
    products ||--o{ inventory_items : "stocked-as"
    categories ||--o{ products : "classifies"
    users ||--o{ carts : "owns"
    carts ||--o{ cart_items : "contains"
    users ||--o{ parent_orders : "places"
    parent_orders ||--{ seller_orders : "splits-into"
    seller_orders ||--o{ order_lines : "contains"
    seller_orders ||--o| shipments : "shipped-as"
    parent_orders ||--o{ payments : "paid-by"
    payments ||--o{ payment_receipts : "evidenced-by"
    seller_orders ||--o{ inventory_reservations : "reserves"
    inventory_items ||--o{ inventory_reservations : "held-in"
    inventory_items ||--o{ stock_movements : "moves"
    journal_entries ||--o{ journal_lines : "posts"
    ledger_accounts ||--o{ journal_lines : "in"
    journal_entries ||--o| journal_entries : "reverses"
    seller_orders ||--o| commission_records : "commission-of"
    sellers ||--o{ settlements : "settled-in"
    settlements ||--o{ settlement_lines : "comprises"
    users ||--o{ notifications : "receives"
    seller_orders ||--o| reviews : "reviewed-as"
    users ||--o{ audit_logs : "acts-in"
    seller_orders ||--o{ outbox_events : "emits"
```

أسماء الجداول/الحقول نهائية في Phase 1 (Flyway)؛ هذا الرسم يثبّت العلاقات والملكية والحدود فقط — لا يُقرأ كـ DDL.

**روابط:** [ARCHITECTURE.md](ARCHITECTURE.md) (حدود الوحدات) · [SECURITY_MODEL.md](SECURITY_MODEL.md) (الأذونات على الجداول وعزل البائع) · [ADR-002](ADR/ADR-002-inventory-locking.md) · [ADR-003](ADR/ADR-003-ledger-immutability.md) · [SYSTEM_OVERVIEW.md](SYSTEM_OVERVIEW.md) (Q-04 عمولات، Q-06 تسويات، Q-09 KYC)
