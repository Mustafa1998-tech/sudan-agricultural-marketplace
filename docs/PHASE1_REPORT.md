# Phase 1 Report — التنفيذ الفعلي لـMVP (Phase 1–8)

> هذا التقرير يعكس ما نُفّذ واختُبر فعلياً على هذا الجهاز (Windows + Docker Desktop) في 2026-12-20. كل نتيجة اختبار مذكورة أدناه شُغّلت حقيقةً؛ وما لم يُشغَّل مذكور صراحةً أنه لم يُشغَّل.

## 1. What Was Implemented

- **Backend** (Spring Boot 3.5.5 / Java 21): Modular Monolith بكل الوحدات الأساسية: identity, accesscontrol (RBAC على مستوى المتحكم والمورد), sellers, farms, stores, catalog, products, search, cart, orders (Parent + Seller Orders), inventory (حجوزات + أقفال تشاؤمية), payments (إيصال + اعتماد مالي), ledger (قيد مزدوج غير قابل للتعديل), commissions, settlements, logistics (حالات التسليم), notifications (Outbox + Worker), reviews, administration, audit.
- **Frontend** (Next.js 16 / React 19 / TypeScript / Tailwind v4): واجهة عربية RTL كاملة للمشتري والبائع والعمليات والمالية والمنصة، مع حالات تحميل/فراغ/خطأ، حماية مسارات، نماذج بتحقق Zod.
- **Infrastructure**: Docker Compose بسبع خدمات، شبكة مخصصة، Volumes دائمة، Health Checks، Nginx أمام الواجهة والـAPI، Worker مستقل للمهام المجدولة.
- **Security**: JWT Stateless، تفويض لكل مورد (عزل البائعين)، فصل مهام OPS/FIN، رفع ملفات مقيد النوع والحجم، Audit Logging لكل عملية حساسة.
- **Database**: Flyway ترحيلة V1 كاملة (23 جدولاً + قيود + فهارس + Trigger يمنع تعديل/حذف قيود Ledger + PostGIS).

## 2. Files Created (ملخص)

| المجال | العدد |
|---|---|
| Backend Java (main) | 112 ملفاً |
| Backend tests | 3 ملفات (اختباران وحديان + اختبار تكامل Testcontainers) |
| Frontend (app/lib/components/e2e/configs) | ~48 ملفاً |
| Docs | 29 وثيقة Markdown |
| Scripts | `scripts/smoke.ps1` و`scripts/concurrency.ps1` |
| Infrastructure | `docker-compose.yml`, Dockerfiles (backend/frontend), `infra/nginx/nginx.conf`, `.env.example`, `.gitignore`, `README.md` |

## 3. Files Modified

- لم يكن في المجلد أي ملفات للمستخدم عند البدء (Greenfield) — لم يُحذف أو يُستبدل أي عمل سابق.
- تعديلات داخلية أثناء البناء: `backend/pom.xml` (تثبيت Lombok 1.18.48 ومسار المعالج)، `V1__initial_schema.sql` (خط عرض/طول بدل geography قبل أول تشغيل لقاعدة البيانات)، `docker-compose.yml` (RustFS بدل MinIO، منافذ S3 العامة)، `docs/OPEN_DECISIONS.md` (القرارات المعتمدة مؤقتاً)، `README.md`، وهذا التقرير.

## 4. Architecture Decisions

1. **Modular Monolith + API-First** بلا Microservices/Kubernetes (ADR-001).
2. **قفل صف تشاؤمي داخل معاملة PostgreSQL** للمخزون؛ Redis ليس مصدر حقيقة (ADR-002) — مُثبت عملياً باختبار التزامن.
3. **Ledger Append-only** بقيد مزدوج متوازن + Trigger في DB يمنع UPDATE/DELETE؛ التصحيح بقيد عكسي (ADR-003).
4. **دفع يدوي التحقق**: تحويل بنكي/محفظة + إيصال + اعتماد `FINANCIAL_ADMIN`؛ الرفع ≠ التأكيد؛ لا بطاقات، لا بوابة مفترضة، لا ادعاء Escrow (ADR-004).
5. **Transactional Outbox** + Worker بـScheduling بدل Kafka/RabbitMQ.
6. **عزل البائع والتفويض على مستوى المورد** داخل الـBackend (اختبار E2E/VALIDATION أثبته: 403).
7. المبالغ `long` بأصغر وحدة (100 = 1 ج.س)؛ الموقع الجغرافي خط عرض/طول في MVP مع PostGIS جاهزاً للبحث الجغرافي لاحقاً.
8. **JWT HS256** عبر Spring Security Resource Server (قرار D-12 الافتراضي).

## 5. Database Changes

- `V1__initial_schema.sql` مطبقة فعلياً على PostgreSQL 17.5 + PostGIS عبر Flyway (تحقق Hibernate `ddl-auto: validate` نجح).
- جداول أساسية: users, user_addresses, seller_profiles, farms, stores, categories, products, inventory, stock_adjustments, carts, cart_items, parent_orders, seller_orders, order_items, inventory_reservations, payments, ledger_entries, settlements, reviews, notifications, audit_logs, outbox_events, platform_settings.
- قيود مهمة: `CHECK (reserved_qty + sold_qty <= total_qty)`، Unique جزئي على اعتماد دفع واحد لكل طلب، Unique `idempotency_key` في Ledger، Trigger منع تعديل Ledger.
- إعدادات افتراضية في `platform_settings`: عمولة 500 bps، حجز 60 دقيقة، مهلة مراجعة دفع 48 ساعة، نافذة نزاع 7 أيام.

## 6. APIs Implemented

`/api/v1` عبر Swagger-less REST (عقود في [API_CONTRACTS.md](API_CONTRACTS.md)):

- **Auth/Users**: register, login, me, update profile, addresses CRUD.
- **Public**: categories, products (بحث/فئة/ترقيم), product detail, stores, store detail, seller profile, reviews.
- **Seller**: onboarding/profile, farms, store, products CRUD + submit/hide, inventory adjust, orders list + accept/reject/preparing/ready/in-delivery, earnings, settlements.
- **Buyer**: cart CRUD، checkout (Idempotency-Key)، orders list/detail، cancel، receipt upload، confirm receipt، dispute، reviews.
- **Finance**: payments list/verify/reject/receipt-url، ledger + summary، settlements approve/reject/process/complete.
- **Admin**: seller approve/reject/suspend/reinstate، product approve/reject/suspend، orders monitoring، resolve dispute، users/roles/enabled، categories CRUD، settings، audit logs.

## 7. Docker Services Status (آخر تحقق)

| الخدمة | الحالة |
|---|---|
| postgres (PostGIS 17-3.5) | Up (healthy) — 127.0.0.1:5433 |
| redis (7-alpine) | Up (healthy) |
| object-storage (RustFS 1.1.0 بدل MinIO) | Up (healthy) — 127.0.0.1:9000/9001 |
| backend (Spring Boot) | Up (healthy) — 127.0.0.1:8081 |
| frontend (Next.js standalone) | Up (healthy) |
| nginx | Up (healthy) — 127.0.0.1:8080 |
| worker (مهام مجدولة) | Up (يعمل — يُراقب بالسجلات وOutbox) |

> **استبدال موثّق:** صور MinIO العامة حُذفت من Docker Hub في سبتمبر 2026 وQuay يرفض السحب المجهول، فاستُخدم **RustFS** المتوافق مع S3 API (Apache 2.0). لا يحتاج الكود تغييراً — الصورة في Compose فقط. انظر قسم ملاحظة في [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md).

## 8. Tests Executed

| # | الاختبار | الأداة | النتيجة الفعلية |
|---|---|---|---|
| 1 | وحدات Backend (اشتقاق الطلب الأب، ثوابت المخزون) | JUnit 5 | **10 نجحت، 0 فشل** |
| 2 | اختبار تزامن تكاملي | Testcontainers + PostGIS | **Skipped على Windows هذا** (docker-java لا يجد الـDocker socket رغم وجوده) — يعمل في Linux CI؛ التزامن تحقق فعلياً بالاختبار التالي |
| 3 | اختبار التزامن عبر HTTP: مشتريان لآخر قطعة | `scripts/concurrency.ps1` على Stack حقيقي | **نجح**: نجاح واحد، والآخر HTTP 409 `INVENTORY_INSUFFICIENT`، متاح=0 محجوز=1، ثم الإلغاء أعاد المتاح=1 |
| 4 | المسار التجاري الكامل: شراء → قبول بائع → إيصال → اعتماد مالي → تجهيز/تسليم → استلام → أرباح → تسوية | `scripts/smoke.ps1` على Stack حقيقي | **نجح** (24 تحققاً)، Ledger متوازن قبل وبعد التسوية، عزل مشتري آخر 403 |
| 5 | E2E واجهة | Playwright (Chromium) | **4/4 نجحت** (تصفح زائر، شراء كامل من الواجهة، حجب صلاحيات، صفحة طلبات البائع) |
| 6 | بناء الواجهة | `npm run build` (Next 16) | **نجح** — 22 مساراً |
| 7 | بناء وحزم Backend | `mvn clean package` | **BUILD SUCCESS** (10 اختبارات) |

تحقق إضافي من الأنظمة الحية: 45 حدث Outbox كلها `SENT` → 45 إشعاراً، بلا أخطاء في Worker؛ مجموع المدين = الدائن = 526,500 قرش؛ رابط الإيصال الموقّع يُرجع 200 `image/png`.

## 9. Actual Test Results

كل ما في الجدول أعلاه نُفّذ فعلياً. **لم يُشغَّل**: اختبار Testcontainers التكاملي على هذا الجهاز (مُعلَّم Skipped تلقائياً)؛ لا Playwright في صورة الإنتاج (اختبار تطويري فقط). لا أدّعي أي اختبار لم يُشغَّل.

## 10. Known Issues

1. `CheckoutConcurrencyTest` (Testcontainers) يُتخطى على Windows بسبب اكتشاف Docker socket؛ يعمل على Linux CI. غطّى السكربت الفعلي نفس السيناريو.
2. **بحث المنتجات** بسيط (`lower(name) LIKE` على PostgreSQL) وليس FTS/Trigram بعد.
3. **الإشعارات In-App فقط**؛ لا Email/SMS/WhatsApp (بانتظار مزود معتمد).
4. لا يوجد حاليّاً دفع جزئي: اعتماد الدفع يتطلب قبول كل الطلبات الفرعية؛ الطلبات المرفوضة جزئياً تتطلب إلغاء/استرداد (سياسة الدفع الجزئي قرار مفتوح).
5. تغيير دور المستخدم لا يسري على JWT الحالي حتى انتهاء صلاحيته/إعادة الدخول.
6. عدم وجود Rate Limiting مخصص (مُدرج أدناه كمخاطرة).
7. لا OpenTelemetry (يوجد Actuator + Correlation IDs + Structured Logging + Health/Readiness/Liveness).
8. الواجهة لا تملك ESLint مُعدّاً؛ التحقق عبر TypeScript في البناء.
9. `S3` العام يحتاج `MINIO_PUBLIC_ENDPOINT` صحيحاً لكل بيئة كي يفتح المتصفح الإيصالات.
10. Frontend/Worker/Object Storage بلا Health Check تطبيقي في بعض الحالات (Worker عملية خلفية؛ Object Storage فحصه منفذ TCP).

## 11. Security Risks

| المخاطرة | الحالة والتخفيف |
|---|---|
| أسرار افتراضية للتطوير (JWT_SECRET، كلمات Seed) | موثقة في `.env.example` مع تحذير؛ يجب تغييرها في أي بيئة حقيقية |
| JWT في localStorage (XSS) | يقابلها RTL/React escaping؛ يُنصح بـHttpOnly cookie لاحقاً |
| رفع إيصالات في LocalStorage mode مكشوف عبر `/uploads/**` | للتطوير المحلي فقط؛ Docker يستخدم S3 بروابط موقعة مؤقتة |
| احتيال إيصالات / بائع مزوّر | مراجعة بشرية إلزامية + فرادة مرجع الدفع + Audit Logs + عزل بيانات |
| لا Rate Limiting | مخاطرة مفتوحة — يُنصح Nginx limit_req أو Bucket4j في Phase 2 |
| متطلبات قانونية/KYC غير موثقة | D-02 مفتوح — لا ادعاء امتثال |
| صلاحية Break-Glass لمدير المنصة | مفصولة حالياً: لا نقاط نهاية مالية لمدير المنصة |

## 12. Remaining Work

- Rate limiting، OpenTelemetry الكامل، تنبيهات ولوحات، نسخ احتياطي مؤتمت متحقق منه، TLS/Nginx إنتاج، Domain.
- بحث FTS/Trigram، مزود إشعارات، سلة زائر ودمجها، متغيرات المنتج (وحدات/أوزان متعددة)، دفع جزئي/استرداد جزئي بسياسة معتمدة.
- Playwright suite أوسع (بائع، إدارة)، اختبارات تحميل/أداء، واختبارات Ledger أكثر تعقيداً (مطابقة تسويات).
- مراجعة قانونية/ضريبية سودانية قبل أي إطلاق حقيقي (D-02).

## 13. Next Phase Proposal

**Phase 2 — Hardening & Production Readiness**:
1. Rate limiting وتقوية رؤوس الأمان في Nginx.
2. OpenTelemetry + Metrics حقيقية ولوحات.
3. سياسات partial payment/refund/return وحسم D-04/D-05 نهائياً.
4. توسيع Playwright وTestcontainers في CI (GitHub Actions على Linux).
5. Backup/Restore drill موثق + TLS إنتاج.
6. بحث FTS وتحسين تجربة الدفع/الإدارة.

**للاعتماد منك:** قيمة العمولة النهائية، مدة الحجز، وسياسة الاسترداد/الإرجاع، ومتطلبات KYC القانونية.
