# Phase 0 Report — تقرير Phase 0: Discovery & Architecture

**الحالة: مكتمل كوثائق للمراجعة — بانتظار موافقة المستخدم قبل أي انتقال إلى Phase 1.**
**لا يوجد أي كود برمجي في المشروع حتى الآن، ولم يُنفَّذ أي اختبار (لا شيء لتشغيله بعد).**

## 1. What Was Implemented (نطاق هذه المرحلة)

فحص المجلد (كان فارغاً تماماً — Greenfield، لا عمل قائم لحذفه)، تحليل المتطلبات، تصميم المعمارية والرحلات وسير العمل، دون أي برمجة وفق تعليمات Phase 0:

- تحليل أدوار: GUEST, BUYER, BUSINESS_BUYER, SELLER, OPERATIONS_ADMIN, FINANCIAL_ADMIN, PLATFORM_ADMIN (مع فصل مهام OPS عن FIN).
- معمارية Modular Monolith + API-First، 20 وحدة أعمال بحدود اعتماد وملكية بيانات لكل وحدة.
- نموذج بيانات منطقي أولي (PostgreSQL 17 + PostGIS) دون كود SQL.
- آلات حالات: طلب (12 حالة + اشتقاق Parent مقترح)، دفع (8 حالات)، مخزون، بائع، منتج، تسوية.
- 28 رحلة مستخدم J-01..J-28، و45 شاشة، و55 إجراء زر ACT-001..055، وخارطة تنقل لكل دور.
- نموذج أمان (RBAC + تفويض على مستوى المورد + عزل بائعين)، وعقود API، وخطة نشر Docker مستهدفة.
- فحص توافقات إصدارات (ديسمبر 2026) مع 4 ADR وسجل مخاطر.
- قائمة قرارات مفتوحة موحّدة D-01..D-18 (لا قرار تجاري/قانوني/مالي غامض قُدّم كحقيقة).

## 2. Files Created (29 ملفاً)

| الملف | الوصف |
|---|---|
| `README.md` | فهرس المشروع وحالته |
| `docs/PHASE0_REPORT.md` | هذا التقرير |
| `docs/SYSTEM_OVERVIEW.md` | النطاق، النموذج، الفاعلون، MVP/Phase2/Future |
| `docs/ARCHITECTURE.md` | الوحدات العشرون، الاعتماديات، Outbox/Worker، مخططات Mermaid |
| `docs/DATABASE_DESIGN.md` | كيانات، قيود، فهارس، PostGIS، أقفال، Flyway (منطقي) |
| `docs/SECURITY_MODEL.md` | Spring Security، عزل بائعين، فصل واجبات |
| `docs/API_CONTRACTS.md` | `/api/v1`، غلاف ردّ موحّد، Idempotency، كتالوج أخطاء ونقاط نهاية MVP |
| `docs/DEPLOYMENT_GUIDE.md` | تصميم Docker Compose المستهدف (غير منفَّذ) |
| `docs/TECHNOLOGY_COMPATIBILITY_REPORT.md` | فحص الإصدارات وتثبيتها المشروط بـ Phase 1 |
| `docs/RISK_REGISTER.md` | R-01..R-16 |
| `docs/MVP_SCOPE.md` | فصل MVP/Phase2/Future الصريح |
| `docs/OPEN_DECISIONS.md` | **D-01..D-18 — قرارات تحتاج موافقتك** |
| `docs/ROLE_PERMISSION_MATRIX.md` | 40 قدرة × 7 أدوار |
| `docs/playbooks/USER_JOURNEY_AND_WORKFLOW_PLAYBOOK.md` | J-01..J-28 كاملة الهيكل |
| `docs/SCREEN_CATALOG.md` | PUB/AUTH/BUY/SEL/OPS/FIN/ADM — 45 شاشة |
| `docs/NAVIGATION_MAP.md` | تنقّل كل دور + قواعد حماية مسارات |
| `docs/BUTTON_ACTIONS_CATALOG.md` | ACT-001..055 |
| `docs/ORDER_STATE_MACHINE.md` | جدول انتقالات كامل + اشتقاق Parent مقترح |
| `docs/PAYMENT_STATE_MACHINE.md` | دفع يدوي التحقق، منع تكرار، قيود Ledger |
| `docs/INVENTORY_WORKFLOW.md` | معادلة مخزون + 10 سيناريوهات + منع بيع زائد |
| `docs/SELLER_ONBOARDING_WORKFLOW.md` | اعتماد بائع/مزرعة/متجر |
| `docs/PRODUCT_MODERATION_WORKFLOW.md` | Draft→…→Published |
| `docs/SETTLEMENT_WORKFLOW.md` | مستحقات بائع حتى الإغلاق |
| `docs/NOTIFICATION_MATRIX.md` | 25 حدثاً، In-App في MVP |
| `docs/EXCEPTION_SCENARIOS.md` | EXC-01..16 |
| `docs/E2E_TEST_SCENARIOS.md` | E2E-01..10 (A–J) — تصميم Playwright فقط |
| `docs/ADR/ADR-001..004` | Monolith، قفل مخزون، ثبات Ledger، دفع يدوي |

## 3. Files Modified

لا شيء — المجلد كان فارغاً عند البدء (تم التحقق بالفحص).

## 4. Architecture Decisions (مقترحة، موسومة Proposed في ADR)

1. **Modular Monolith + API-First**، لا Microservices/Kubernetes في MVP — [ADR-001](ADR/ADR-001-modular-monolith.md).
2. **مخزون:** قفل صف تشاؤمي داخل معاملة PostgreSQL هو مصدر الحقيقة؛ Redis ليس مخزن مخزون — [ADR-002](ADR/ADR-002-inventory-locking.md).
3. **Ledger:** Append-only متوازن (Debit=Credit لكل قيد)، تصحيح بـ Reversal فقط، منع تعديل/حذف على مستوى DB والتطبيق — [ADR-003](ADR/ADR-003-ledger-immutability.md).
4. **دفع:** تحويل + إيصال + مراجعة بشرية من FINANCIAL_ADMIN؛ الرفع لا يعني التأكيد؛ لا بطاقات، لا بوابة مفترضة، لا Escrow — [ADR-004](ADR/ADR-004-payment-verification-manual.md).
5. **أحداث:** Transactional Outbox داخل نفس DB، Worker بـ Spring Scheduling، بلا Kafka/RabbitMQ في MVP.
6. **أمان:** تفويض Backend على مستوى المورد لكل endpoint (إخفاء أزرار الواجهة ليس حماية أبداً).

## 5. Database Changes

لا تغييرات schema منفّذة (Phase 0). التصميم المنطقي الأولي موثّق في [DATABASE_DESIGN.md](DATABASE_DESIGN.md): كيانات الوحدات، PK/FK/Unique/Check، فهارس، أعمدة تدقيق، PostGIS geometry، جدول Outbox، مفاتيح Idempotency، واستراتيجية Flyway (منع Hibernate auto-update في الإنتاج).

## 6. APIs Implemented

لا شيء منفَّذ. عقود MVP موثّقة في [API_CONTRACTS.md](API_CONTRACTS.md) (منهجيات/مسارات/أدوار/Idempotency/أكواد أخطاء) لتوليد OpenAPI من المتحكمات في Phase 1.

## 7. Docker Services Status

لم تُنشأ أي خدمة. التصميم المستهدف (frontend/backend/worker/PostgreSQL17+PostGIS/Redis/MinIO/Nginx، شبكة مخصصة، Volumes، Health Checks، أسرار خارج Git، منفذ DB على 127.0.0.1 فقط للتطوير) موثّق في [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) وينفَّذ ويُتحقّق منه في Phase 1.

## 8. Tests Executed

**صفر اختبارات منفّذة — بصدق:** لا كود يُختبر بعد. ما تم هو تحقق وثائقي آلي على الملفات نفسها: عدد الرحلات J (28 فريداً)، الشاشات (45)، الإجراءات ACT (55)، سيناريوهات E2E (10)، الاستثناءات EXC (16)، وغياب تقنيات ممنوعة كاختيارات (ASP.NET/NestJS/Prisma مذكورة فقط كبدائل مرفوضة نصاً).

## 9. Actual Test Results

تصميم اختبارات مكتمل على الورق: ~[E2E_TEST_SCENARIOS.md](E2E_TEST_SCENARIOS.md) E2E-01..10 تغطي الشراء، تعدد البائعين (Parent+3)، سير بائع، تزامن آخر قطعة، تحقق دفع، تسوية، وعزل بائع عبر API مباشر — كلها للتنفيذ بدءاً من Phase 1، ولا نتيجة تشغيل مدّعاة.

## 10. Known Issues

1. **ترقيم Q-xx محلي متفاوت** بين ملفات Phase 0 (قد يعني Q-01 أشياء مختلفة) — عُولج بتوحيد D-01..D-18 في [OPEN_DECISIONS.md](OPEN_DECISIONS.md) كمرجع وحيد.
2. **تعريف المخزون:** `available = total − reserved − sold` — تخزين `available` كعمود مستقل قد ينحرف؛ يُحسم باشتقاقه أو قيد CHECK في تصميم DB التنفيذي (Phase 1/5).
3. سطر مكرر مرجعي `Paid→Preparing` في جدول انتقالات الطلب — يُنظَّف عند أول تعديل.
4. [EXCEPTION_SCENARIOS.md](EXCEPTION_SCENARIOS.md) جداول طويلة الأسطر (مقروءة كـ Markdown لكن كثيفة عند المراجعة البصرية).

## 11. Security Risks (من سجل المخاطر)

احتيال بائعين/إيصالات مزوّرة (R-محتملة: مراجعة بشرية إلزامية + فرادة مرجع)، بيع زائد بتزامن (قفل DB)، تسرب عزل بائعين (تفويض لكل مورد + اختبار E2E-07)، تعديل قيود مالية (منع DB)، رفع ملفات ضار (تحقق نوع/حجم + تخزين MinIO خاص)، وغياب متطلبات قانونية موثّقة (D-02). التفاصيل R-01..R-16 في [RISK_REGISTER.md](RISK_REGISTER.md).

## 12. Remaining Work

كل مراحل التنفيذ 1–8 لم تبدأ. القرارات D-01..D-18 بانتظارك (الأحرج قبل مراحلها: D-12 قبل Phase 2، D-02/D-10 قبل Phase 3، D-04/D-05 قبل Phase 5، D-03/D-06/D-09 قبل Phase 6، D-07/D-08 قبل Phase 7).

**التحقق الختامي (قائمة §21):** كل دور له رحلات ✅ · رحلات↔شاشات↔تنقّل↔أزرار↔API مربوطة بمعرّفات ✅ · آلات حالات طلب/دفع/مخزون/تسوية ✅ · استثناءات وAudit لكل عملية حساسة ✅ · E2E لكل رحلة أساسية ✅ · MVP منفصل عن Future ✅ · لا ادعاء بوابة/Escrow/متطلب قانوني غير موثّق ✅.

## 13. Next Phase Proposal

**Phase 1 — Infrastructure Foundation** (بعد موافقتك الصريحة فقط): إنشاء هيكل المشروع، Docker Compose بالخدمات السبع، تشغيل PostgreSQL 17+PostGIS/Redis/MinIO حقيقياً داخل Docker، Spring Boot API وNext.js بهيكل أولي، Flyway بأول ترحيلة، Health/Readiness، Logging مهيكل، وتثبيت إصدارات patch الدقيقة بعد Smoke Test فعلي — مع تقرير تسليم Phase 1 بالأدلة نفسها، دون ادعاء أي اختبار لم يُشغَّل.

**المطلوب منك الآن:** اعتماد Phase 0، وحسم/تعليق على D-01..D-18 (خصوصاً D-01 النطاق الجغرافي، D-04 ترتيب القبول/الدفع وTTL الحجز، D-03/D-06 الدفع والعمولة) أو تفويض اعتماد المقترحات الموثّقة مؤقتاً لحين توفر معلومات تشغيلية.
