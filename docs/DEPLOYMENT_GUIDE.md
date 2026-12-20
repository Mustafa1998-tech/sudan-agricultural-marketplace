# دليل النشر (Deployment Guide) — Sudan Agricultural Marketplace

> **Target design — not yet implemented (Phase 1)** · تصميم مستهدف — لم يُنفَّذ بعد (Phase 1)
>
> **الحالة:** Phase 0 — خطة مخططة فقط (Planned — Not Executed). لا توجد ملفات Docker Compose ولا أي بنية تحتية منشورة في هذه المرحلة؛ كل ما يلي هو التصميم الذي سيُنفَّذ في Phase 1.
> **اللغة:** العربية، مع المصطلحات الإنجليزية بين قوسين.
> الروابط ذات الصلة: [API_CONTRACTS.md](./API_CONTRACTS.md) · [ROLE_PERMISSION_MATRIX.md](./ROLE_PERMISSION_MATRIX.md)

## 1. الأساس التقني المعتمد (Baseline)

| العنصر | القيمة المعتمدة |
|---|---|
| Backend | Java 25 LTS (مخطط Planned) / بديل احتياطي Java 21 LTS (Fallback) |
| Framework | Spring Boot 4.1.x — يُثبَّت الإصدار الدقيق (Pinned) في Phase 1 |
| Database | PostgreSQL 17 + PostGIS 3.5 |
| Migrations | Flyway (تعمل عند بدء التشغيل — انظر §7) |
| Frontend | Next.js 16.x + Node.js 22 LTS |
| Cache / Jobs | Redis |
| Object Storage | MinIO (صور المنتجات + إيصالات الدفع) |
| Reverse Proxy | Nginx |
| الحاويات (Containers) | Docker Compose |

## 2. خدمات Docker Compose (Services)

بيئة تشغيل واحدة موحّدة عبر Docker Compose في التطوير المحلي (Local Development) والبيئات المشتركة (Shared Environments)؛ الترقية لاحقًا إلى منسّق حاويات (Orchestrator) — **قرار مفتوح Q-DEP-01**.

| الخدمة (Service) | الوظيفة | الصورة/البناء (Image/Build) — Phase 1 | المنفذ (Port) |
|---|---|---|---|
| `nginx` | بوابة الدخول الوحيدة (Reverse Proxy)، إنهاء TLS، توجيه الطلبات | صورة Nginx مثبّتة الإصدار | `80` / `443` (الوحيدة المنشورة خارجيًا في الإنتاج) |
| `frontend` | Next.js 16.x (واجهة المستخدم — SSR) | يُبنى من `Dockerfile` خاص بالمشروع (Node 22 LTS) | داخلي `3000` |
| `backend` | Spring Boot API (`/api/v1`) | يُبنى من `Dockerfile` (Java 25 LTS؛ Fallback ‏21) | داخلي `8080` |
| `worker` | عامل خلفي (Background Worker): إشعارات، مهام دورية، معالجة ملفات | نفس صورة `backend` بوضع تشغيل مختلف (Profile) | لا منفذ — داخلي فقط |
| `postgres` | PostgreSQL 17 + PostGIS 3.5 (قاعدة البيانات الرئيسية + الجغرافيا) | صورة Postgres مع PostGIS 3.5 مثبّتة الإصدار | داخلي `5432` — وفي التطوير المحلي فقط: `127.0.0.1:5432` (انظر §6) |
| `redis` | التخزين المؤقت (Cache)، الطوابير، مفاتيح التكرارية (Idempotency Keys) | صورة Redis مثبّتة الإصدار | داخلي `6379` |
| `minio` | تخزين الكائنات (Object Storage): صور المنتجات وإيصالات الدفع | صورة MinIO مثبّتة الإصدار | داخلي `9000` (ووحدة تحكم `9001` في التطوير المحلي فقط) |

قواعد عامة:

- تُثبَّت إصدارات جميع الصور (Image Tags) ولا يُستخدم `latest` في أي بيئة مشتركة؛ التثبيت الدقيق (Pinning) يتم في Phase 1.
- لا تُنشر منافذ (Published Ports) لأي خدمة غير `nginx` في الإنتاج؛ في التطوير المحلي تُنشر فقط على `127.0.0.1`.
- ترتيب البدء عبر `depends_on` مع Healthchecks (§5) وليس بمجرد بدء الحاوية.

## 3. الشبكة المخصصة (Dedicated Network)

- شبكة جسر مخصصة واحدة (Dedicated Bridge Network) بأسلوب Compose الافتراضي معزّزة التسمية، مثل `sudan-marketplace-net`، تربط جميع الخدمات.
- اكتشاف الخدمات (Service Discovery) يكون باسم الخدمة داخل الشبكة (`postgres:5432`، `redis:6379`، `minio:9000`، `backend:8080`) — لا عناوين IP ثابتة ولا أسماء مضيف (Hostnames) للجهاز المضيف.
- لا اتصال مباشر من الإنترنت بأي خدمة داخلية؛ المسار الوحيد: عميل ← `nginx` (منفذا 80/443) ← `frontend` / `backend`.
- بيئات منفصلة (عزل الشبكة بين Dev/Staging/Prod): **قرار مفتوح Q-DEP-02**.

## 4. وحدات التخزين الدائمة (Persistent Volumes)

| الحجم (Volume) | يُخزِّن | ملاحظة |
|---|---|---|
| `postgres-data` | بيانات PostgreSQL 17 | أهم حجم — النسخ الاحتياطي يتم على مستواه (§8) |
| `redis-data` | بيانات Redis (AOF/RDB) | إن فُقدت تدهورت الأداء ولم تُفقد بيانات مالية قاطعة (القرار المالي في PostgreSQL) — سياسة الثبات (Persistence) **قرار مفتوح Q-DEP-03** |
| `minio-data` | دلاء (Buckets) الصور والإيصالات | تشغيل نسخ الإصدارات (Versioning) على دلاء الإيصالات: **قرار مفتوح Q-DEP-04** |
| `backend-logs` | سجلات (اختياري) | يُفضَّل جمع السجلات على stdout وتوجيهها لمنصة مركزية لاحقًا — **قرار مفتوح Q-DEP-05** |

قاعدة تشغيل إلزامية:

> **ممنوع منعًا باتًا** استخدام `docker compose down -v` في العمليات العادية (Normal Operations) — لأن `-v` يحذف وحدات التخزين المسمّاة (Named Volumes) بما فيها بيانات قاعدة البيانات نهائيًا. الإيقاف العادي يكون `docker compose down` دون `-v`، ولا يُستخدم `-v` إلا في التطوير المحلي المقصود (إعادة بناء قاعدة تطوير من الصفر) وبعد تأكيد صريح.

## 5. فحوص الصحة والجاهزية (Health / Readiness)

| العنصر | الآلية | الاستخدام |
|---|---|---|
| `backend` | Spring Actuator: `GET /actuator/health` (يشمل فحوص قاعدة البيانات وRedis وMinIO) + `liveness` / `readiness` منفصلان | Healthcheck في Compose؛ تجاوز الجاهزية (Readiness) يوقف توجيه Nginx للخدمة دون إيقافها |
| `postgres` | `pg_isready` | شرط بدء `backend` |
| `redis` | `redis-cli ping` | شرط بدء `backend` / `worker` |
| `minio` | فحص HTTP على منفذ الواجهة الصحية | شرط بدء الخدمات الكاتبة |
| `frontend` | `GET /` على منفذ 3000 | Healthcheck أساسي |
| `worker` | فحص نبض (Heartbeat) داخلي | كشف تعليق المعالجة — تفاصيله في Phase 1 |

- لا تُوجَّه حركة حقيقية لخدمة غير جاهزة (Not Ready)؛ الجاهزية (Readiness) ≠ مجرد بدء العملية (Liveness).
- فصل نقاط القراءة (Liveness) والجاهزية (Readiness) وضبط الفواصل/العتبات: Phase 1 (مع مراقبة Actuator في §9).

## 6. متغيرات البيئة والأسرار (Environment Variables & Secrets)

- تُعرَّف كل الإعدادات الحساسة والمتغيرة بمتغيرات بيئة (Environment Variables) تُقرأ عند بدء التشغيل — لا قيم مكتوبة داخل الصور (Images) ولا داخل كود المصدر.
- ملف `.env` **خارج Git إطلاقًا** (يُتجاهل عبر `.gitignore`)؛ ولا يُرفع أي سر حقيقي إلى المستودع أبدًا. يُحتفظ فقط بملف نموذجي `.env.example` بقيم فارغة/وهمية موضّحة.
- الأسرار في الإنتاج تُدار من مدير أسرار خارجي (External Secret Manager) أو آلية المنصة المستضيفة — **قرار مفتوح Q-DEP-06** (اختيار الأداة محجوز لـ Phase 1).
- تدوير الأسرار (Secret Rotation) وإلغاء الوصول عند الحاجة: إجراء موثّق في Phase 1.

| المجموعة | المتغيرات (أسماء فقط — لا قيم هنا) |
|---|---|
| عام | `APP_ENV` (dev/staging/prod)، `APP_PORT` |
| قاعدة البيانات | `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD` (سر) |
| Redis | `REDIS_HOST`, `REDIS_PORT`, `REDIS_PASSWORD` (سر، إن وُجد) |
| MinIO | `MINIO_ENDPOINT`, `MINIO_ACCESS_KEY`, `MINIO_SECRET_KEY` (سر), `MINIO_BUCKET_PRODUCTS`, `MINIO_BUCKET_RECEIPTS` |
| أمان التطبيق | توقيع الرموز/مفاتيح المصادقة (سر) — آلية الرموز موثّقة في [API_CONTRACTS.md](./API_CONTRACTS.md) (§2، Q-API-03) |
| Flyway | `FLYWAY_ENABLED`, `FLYWAY_BASELINE_ON_MIGRATE` (سلوكها في Phase 1) |
| المراقبة | `OTEL_EXPORTER_OTLP_ENDPOINT` (OpenTelemetry — انظر §9)، `LOG_LEVEL` |
| Frontend | عنوان الـ API العام للواجهة (Public API URL) |

**قاعدة منفذ قاعدة البيانات في التطوير (Dev):** عند نشر منفذ PostgreSQL على الجهاز المضيف لأغراض التطوير المحلي، يُربط حصرًا على واجهة الحلقة الراجعة `127.0.0.1:5432` — أبدًا على `0.0.0.0` — حتى لا تكون قاعدة البيانات متاحة من الشبكة المحلية/العامة. في الإنتاج لا يُنشر منفذ قاعدة البيانات أصلًا.

## 7. إدارة قاعدة البيانات عند بدء التشغيل (Flyway on Startup)

- يعمل Flyway **عند بدء تشغيل `backend`** (Migration on Startup) قبل قبول أي حركة: تطبيق ترحيلات (Migrations) `V1__…`, `V2__…` متسلسلة ومرقّمة من مجلد الترحيلات داخل صورة التطبيق.
- قواعد:
  - لا تغييرات مخطط يدوية (Manual Schema Changes) على بيئات مشتركة/إنتاج — كل تغيير عبر ترحيلة Flyway جديدة.
  - فشل أي ترحيلة يمنع الجاهزية (Readiness) ويوقف بدء التشغيل الناجح؛ لا «تشغيل تجريبي» متجاوزًا للفشل.
  - التراجع (Rollback) عبر إصلاح أمامي (Forward-Fix بترحيلة جديدة) وليس بحذف ترحيلات مطبقة — سياسة عدم التراجع للخلف (No Down Migration افتراضي): **قرار مفتوح Q-DEP-07**.
  - تشغيل الترحيلات من نسخة واحدة عند تعدد مثيلات (Single-instance Migration Lock / التشغيل المتزامن المتعدد): آلية القفل في Phase 1.
- ملاحظة قاعدة البيانات: PostgreSQL 17 + PostGIS 3.5 — تُفعَّل إضافة PostGIS ضمن الترحيلة الأولى (`CREATE EXTENSION postgis`) لا يدويًا.

## 8. النسخ الاحتياطي والاسترجاع والتراجع (Backup / Rollback)

### 8.1 النسخ الاحتياطي (Backup Outline)

| العنصر | الخطة |
|---|---|
| قاعدة البيانات | نسخ دوري (Scheduled `pg_dump`/لقطة حجم) خارج الحاوية + قبل كل ترقية كبرى/ترحيلة حساسة |
| MinIO | مزامنة/نسخ دلاء الإيصالات والصور إلى تخزين مستقل (وجهة خارجية: **قرار مفتوح Q-DEP-08**) |
| الإعدادات والأسرار | تُعاد تهيئتها من البيئة (§6) — لا تُنسخ داخل الصور |
| التجربة | اختبار استرجاع مجدول (Restore Drill) في بيئة معزولة — تكراره في Phase 1 |

جدولة النسخ (يومي/أسبوعي)، مدة الاحتفاظ (Retention)، والهدف الزمني للاسترجاع (RTO/RPO): **قرار مفتوح Q-DEP-09**.

### 8.2 التراجع (Rollback Outline)

- **التطبيق:** العودة لوسم صورة سابق (Previous Image Tag) لـ `backend`/`frontend` ثم إعادة النشر، بشرط توافق مخطط قاعدة البيانات (Schema).
- **قاعدة البيانات:** بما أن Flyway يُدار بإصلاح أمامي (§7)، فالتراجع التطبيقي لا يعكس الترحيلات؛ وإن استلزم التراجع استرجاع نسخة احتياطية فذلك إجراء منفصل موثّق ومتعمَّد — لا `down -v` أبدًا في العمليات العادية (§4).
- **التحقق بعد التراجع:** جاهزية الخدمات (§5) + فحص تدخيني (Smoke Test) للمسارات الحرجة (تسجيل دخول، تصفح، إنشاء طلب، رفع إيصال).

## 9. المراقبة والملاحظة (Observability)

| الركيزة | الآلية المخططة |
|---|---|
| الصحة (Health) | Spring Boot Actuator (`/actuator/health`, `liveness`, `readiness`, `info`, `metrics`) — انظر §5 |
| التتبع (Tracing) | OpenTelemetry (مخطط Planned): تتبع موزع (Distributed Tracing) عبر الواجهة ← Nginx ← Backend ← Worker ← PostgreSQL/Redis/MinIO |
| المقاييس (Metrics) | Actuator/Prometheus-style: زمن الاستجابة، الأخطاء 5xx، طول طوابير Worker — جمعها وعرضها في Phase 1، واللوحات والتنبيهات (Alerting) **قرار مفتوح Q-DEP-10** |
| السجلات المهيكلة (Structured Logging) | JSON Lines من `backend` و`worker` إلى stdout: مستوى (Level)، خدمة، `correlationId`، فاعل/مورد عند الحاجة — دون أسرار أو بيانات بطاقات (غير موجودة أصلًا) |
| معرّف الارتباط (Correlation IDs) | `X-Correlation-Id` يُولَّد/يُقبَل عند الحافة ويُمرَّر عبر كل الخدمات ويظهر في كل سجل ورد وحدث تدقيق (انظر [API_CONTRACTS.md](./API_CONTRACTS.md) §7) |

## 10. ملحوظة Windows / Docker Desktop (بيئة التطوير المحلية)

- بيئة التطوير على Windows تتم عبر Docker Desktop (مع WSL 2 Backend — يُفضَّل، **قرار مفتوح Q-DEP-11** لتوثيقه رسميًا في Phase 1)، وكل الخدمات تعمل **داخل الحاويات**.
- **ممنوع تثبيت PostgreSQL أو Redis أو MinIO على نظام Windows المضيف (Host)** — تُشغَّل الحاويات فقط عبر Compose؛ التثبيت المباشر على المضيف يُنشئ انحرافًا بين بيئة المطور والبيئة المشتركة ويُمنع.
- ملاحظات Windows عملية:
  - نهايات الأسطر (CRLF/LF) في ملفات الترحيلات والسكربتات قد تكسر التنفيذ داخل حاويات Linux — تُوحَّد نهايات الأسطر (Line Endings) في Phase 1.
  - مشاركة ملفات بطيئة على مسارات Windows قد تبطئ البناء (Build) — تُفضَّل مسارات داخل نظام WSL 2 عند الحاجة.
  - منفذ قاعدة البيانات المنشور محليًا على `127.0.0.1` فقط (§6).

## 11. Nginx (بوابة الدخول)

- إنهاء TLS (TLS Termination) بمحاذاة شهادات البيئة المشتركة/الإنتاج؛ HTTP يُحوَّل إلى HTTPS في البيئات المشتركة.
- توجيه `/api/` إلى `backend:8080` وبقية الحركة إلى `frontend:3000`؛ تمرير `X-Correlation-Id` وترويسات الحافة القياسية دون تغييرها.
- حد حجم رفع (Upload Size Limit) مناسب لملفات إيصالات الدفع والصور — قيمته الدقيقة **قرار مفتوح Q-DEP-12** (مرتبط بـ Q-API-14 في [API_CONTRACTS.md](./API_CONTRACTS.md)).
- مهل (Timeouts) وضغط (Compression) وترويسات أمان (Security Headers): تُضبط في Phase 1.

## 12. البيئات وترقية الإصدارات (Environments & Promotion)

| البيئة | الغرض | ملاحظة |
|---|---|---|
| Dev (محلي/Windows) | تطوير فردي عبر Compose | منفذ DB على `127.0.0.1` فقط (§6) |
| Staging | اختبار مشترك قبل الإنتاج | نسخة مطابقة للإنتاج قدر الإمكان — **قرار مفتوح Q-DEP-13** (هل توجد قبل الإطلاق؟) |
| Prod | التشغيل الفعلي | أسرار عبر مدير أسرار (§6)، منافذ داخلية فقط (§2) |

- ترقية إصدار (Promotion): نفس وسم الصورة (Image Tag) ينتقل بين البيئات دون إعادة بناء القيم الخاصة بالبيئة (تأتي من متغيرات البيئة §6).
- استضافة الإنتاج النهائية (خادم خاص/سحابة، وبلد/منطقة الاستضافة): **قرار مفتوح Q-DEP-14**.

---

## ملاحظة تنفيذ Phase 1 (2026-12-20) — تحديث الواقع

- **Object Storage:** صور MinIO العامة حُذفت من Docker Hub (سبتمبر 2026) و`quay.io/minio/minio` يرفض السحب المجهول. استُخدم في التنفيذ **RustFS 1.1.0** (`rustfs/rustfs:1.1.0`) المتوافق مع S3 API (Apache 2.0). اسم الخدمة في `docker-compose.yml` هو `object-storage` (منفذ S3 الداخلي 9000، والكونسول 127.0.0.1:9001، ومنفذ S3 العام 127.0.0.1:9000 للتطوير). الكود لا يعتمد على MinIO تحديداً؛ إعادة صورة MinIO (مرآة خاصة مثلاً) لا تتطلب تغيير كود.
- **Presigned URLs:** يجب ضبط `MINIO_PUBLIC_ENDPOINT` على العنوان الذي يراه المتصفح (افتراضي التطوير `http://localhost:9000`)، لأن توقيع الرابط يشمل الـHost.
- **التشغيل الفعلي:** جميع الخدمات السبع شُغّلت بنجاح عبر `docker compose up -d`، وقاعدة PostgreSQL 17/PostGIS داخل Docker فقط، مع منفذ 5433 على 127.0.0.1 للتطوير.
