# Sudan Agricultural Marketplace — سوق المحاصيل الزراعية في السودان

منصة تجارة إلكترونية متعددة البائعين (Multi-Vendor Marketplace) تبدأ من دنقلا والولاية الشمالية، ثم تتوسع لبقية السودان.

## الحالة الحالية

- **Phase 0** (التحليل والمعمارية والتصميم): مكتملة — كل وثائقها في `docs/`.
- **Phase 1–8 (MVP)** منفّذة كتطبيق متكامل: Backend بـSpring Boot، Frontend بـNext.js عربي RTL، Docker Compose، اختبار مسار تجاري كامل.
- التفاصيل والأدلة الفعلية في [تقرير Phase 1](docs/PHASE1_REPORT.md).

## التشغيل السريع (Docker)

```powershell
copy .env.example .env    # ثم عدّل JWT_SECRET وكلمات المرور
docker compose up -d --build
```

| الخدمة | العنوان |
|---|---|
| الواجهة | http://localhost:8080 |
| API (مباشر) | http://localhost:8081 |
| Health | http://localhost:8081/actuator/health |
| PostgreSQL (تطوير فقط) | 127.0.0.1:5433 |
| Object Storage Console | http://localhost:9001 |

> لا تثبّت PostgreSQL أو Redis أو مخدم التخزين محلياً على Windows — كلها داخل Docker.
> لا تستخدم `docker compose down -v` في التشغيل الاعتيادي (يمسح البيانات).

### حسابات تجريبية (بيانات Seed للتطوير فقط)

| الدور | البريد | كلمة المرور |
|---|---|---|
| مدير المنصة | admin@sudanmarket.local | Admin123! |
| مسؤول عمليات | ops@sudanmarket.local | Ops123! |
| مسؤول مالي | finance@sudanmarket.local | Finance123! |
| بائع | seller@sudanmarket.local | Seller123! |
| مشتري | buyer@sudanmarket.local | Buyer123! |
| مشتري ثانٍ | buyer2@sudanmarket.local | Buyer123! |

غيّر هذه الحسابات أو عطّل `SEED_ENABLED` قبل أي بيئة إنتاج.

## الاختبارات

```powershell
# Backend: اختبارات وحدية (+ اختبار تزامن Testcontainers عند توفر Docker متوافق)
backend\mvnw.cmd test        # أو: mvn -f backend\pom.xml test

# اختبار المسار التجاري الكامل على Stack يعمل (Backend على 8081)
powershell -ExecutionPolicy Bypass -File scripts\smoke.ps1

# اختبار التزامن: مشتريان لآخر قطعة — لا بيع زائد
powershell -ExecutionPolicy Bypass -File scripts\concurrency.ps1

# Frontend
cd frontend
npm install
npm run build

# Playwright E2E (يتطلب Stack يعمل على http://localhost:8080)
npx playwright install chromium
npx playwright test
```

## بنية المشروع

```
backend/          Spring Boot Modular Monolith (Java 21) + Flyway + PostgreSQL/PostGIS
frontend/         Next.js 16 (React 19, TypeScript, Tailwind) عربي RTL
docs/             وثائق Phase 0 كاملة + تقرير Phase 1
infra/nginx/      إعداد Nginx للواجهة والـAPI
scripts/          اختبارات التشغيل الحقيقية (Smoke / Concurrency)
docker-compose.yml  الخدمات السبع: frontend, backend, worker, postgres, redis, object-storage, nginx
```

## التقنية

| الطبقة | الاختيار |
|---|---|
| Frontend | Next.js 16.x + React 19.x + TypeScript + Tailwind CSS على Node 22 LTS |
| Backend | Java 21 + Spring Boot 3.5.5 + Spring Web MVC/Security/Data JPA + Hibernate |
| Database | PostgreSQL 17 + PostGIS 3.5 + Flyway |
| Infrastructure | Docker Compose + Redis 7 + S3-compatible storage + Nginx |
| Testing | JUnit 5 + Testcontainers + Playwright (specs جاهزة) |

ممنوعات صريحة: ASP.NET Core / C# / EF Core / NestJS / Prisma. لا Microservices ولا Kubernetes في MVP (Modular Monolith + API-First).

## فهرس الوثائق

### معمارية ونظرة عامة
- [تقرير Phase 1](docs/PHASE1_REPORT.md)
- [تقرير Phase 0](docs/PHASE0_REPORT.md)
- [نظرة عامة على النظام](docs/SYSTEM_OVERVIEW.md)
- [المعمارية](docs/ARCHITECTURE.md)
- [نطاق MVP](docs/MVP_SCOPE.md)
- [تصميم قاعدة البيانات](docs/DATABASE_DESIGN.md)
- [نموذج الأمان](docs/SECURITY_MODEL.md)
- [عقود API](docs/API_CONTRACTS.md)
- [دليل النشر](docs/DEPLOYMENT_GUIDE.md)
- [توافق التقنيات](docs/TECHNOLOGY_COMPATIBILITY_REPORT.md)
- [سجل المخاطر](docs/RISK_REGISTER.md)
- [القرارات المفتوحة](docs/OPEN_DECISIONS.md)

### رحلات المستخدم والشاشات
- [دليل الرحلات وسير العمل](docs/playbooks/USER_JOURNEY_AND_WORKFLOW_PLAYBOOK.md)
- [كتالوج الشاشات](docs/SCREEN_CATALOG.md)
- [خارطة التنقل](docs/NAVIGATION_MAP.md)
- [كتالوج إجراءات الأزرار](docs/BUTTON_ACTIONS_CATALOG.md)
- [مصفوفة الأدوار والصلاحيات](docs/ROLE_PERMISSION_MATRIX.md)

### دورات العمل والحالات
- [آلة حالات الطلب](docs/ORDER_STATE_MACHINE.md)
- [آلة حالات الدفع](docs/PAYMENT_STATE_MACHINE.md)
- [سير عمل المخزون](docs/INVENTORY_WORKFLOW.md)
- [اعتماد البائع](docs/SELLER_ONBOARDING_WORKFLOW.md)
- [مراجعة المنتجات](docs/PRODUCT_MODERATION_WORKFLOW.md)
- [التسويات](docs/SETTLEMENT_WORKFLOW.md)
- [الإشعارات](docs/NOTIFICATION_MATRIX.md)
- [الاستثناءات](docs/EXCEPTION_SCENARIOS.md)
- [سيناريوهات E2E](docs/E2E_TEST_SCENARIOS.md)

### قرارات معمارية (ADR)
- [ADR-001 Modular Monolith](docs/ADR/ADR-001-modular-monolith.md)
- [ADR-002 قفل المخزون](docs/ADR/ADR-002-inventory-locking.md)
- [ADR-003 ثبات دفتر الأستاذ](docs/ADR/ADR-003-ledger-immutability.md)
- [ADR-004 التحقق اليدوي من الدفع](docs/ADR/ADR-004-payment-verification-manual.md)
