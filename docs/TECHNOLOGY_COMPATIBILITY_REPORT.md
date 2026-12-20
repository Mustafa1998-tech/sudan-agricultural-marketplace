# تقرير توافق التقنيات (Technology Compatibility Report) — Sudan Agricultural Marketplace

> **تاريخ الفحص:** ديسمبر 2026 (Dec 2026). **المرحلة:** Phase 0 — توصيات إصدارات، بدون أي كود أو `pom`/`package.json`.
> **قاعدة ملزمة:** الإصدارات الدقيقة (exact patch / digest) تُثبَّت في **Phase 1** حصراً بعد smoke verification (اختبار قبول تشغيلي) على بيئة حقيقية — هذه الوثيقة تثبّت خطوط الإصدار (release lines) والبدائل فقط.
> **وثائق مرتبطة:** [ARCHITECTURE.md](ARCHITECTURE.md) · [SYSTEM_OVERVIEW.md](SYSTEM_OVERVIEW.md) · [RISK_REGISTER.md](RISK_REGISTER.md) · [ADR/ADR-001-modular-monolith.md](ADR/ADR-001-modular-monolith.md)

---

## 1. الخلاصة التنفيذية

| الطبقة | التوصية لـ MVP (Phase 1) | البديل الاحتياطي (Fallback) |
|---|---|---|
| لغة الخلفية | **Java 25 LTS** (أُطلقت Sep 2025، أحدث LTS) | Java 21 LTS |
| إطار الخلفية | **Spring Boot 4.1.x** (أحدث patch آنذاك، ناضج ومناسب) | Spring Boot 3.5.x على Java 21 |
| ORM | Hibernate (Boot-managed) + Hibernate Spatial | — |
| قاعدة البيانات | PostgreSQL 17 + PostGIS 3.5.x (`postgis/postgis:17-3.5`) | — (لا بديل) |
| الترحيلات | Flyway (Boot-managed) | — |
| الواجهة | Next.js 16.x، React 19.x (مضمّن بـ Next)، Node 22 LTS | — |
| التخزين المؤقت | Redis 7.x | — |
| تخزين الملفات | MinIO | — |
| الحافة/التشغيل | Nginx + Docker Compose | — |

**ممنوعات صريحة (Forbidden):** ASP.NET / C# / EF Core، NestJS / Prisma — لا تُستخدم في أي طبقة من هذه المنصة.

---

## 2. تفاصيل الإصدارات المفحوصة (Dec 2026)

### 2.1 Java وSpring Boot

| العنصر | التوصية | التبرير | ملاحظة التوافق |
|---|---|---|---|
| **Java 25 LTS** (سبتمبر 2025) | لغة أساسية مخططة | أحدث إصدار LTS (Long Term Support)؛ نوافذ دعم STS/LTS طويلة مناسبة لمشروع يمتد سنوات | يُشترط نجاح smoke verification في Phase 1؛ عند الفشل → fallback 21 |
| Java 21 LTS (بديل) | Fallback | LTS مجرّب واسع النطاق في المكتبات والتشغيل | مسار آمن معروف |
| **Spring Boot 4.1.x** (أحدث patch مثبت Phase 1) | إطار أساسي | خط إصدار **ناضج ومناسب (mature suitable)** في Dec 2026؛ توازن بين الحداثة وانتشار المجتمع/المكتبات | تجنّب 4.2.0 (Nov 2026) للإطلاق الأول |
| Spring Boot 4.2.0 (نوفمبر 2026) | **مؤجل — يُمنع في MVP** | إصدار حديث جداً عند إطلاق MVP؛ مخاطر bleeding-edge (انظر [RISK_REGISTER.md](RISK_REGISTER.md) R-08) | يُعاد تقييمه بعد نضجه وممكن ترحيل لاحق |
| Spring Boot 3.5.x | Fallback مع Java 21 | خط مستقر مجرّب | إن تعذر 4.1.x على Java 25 في smoke |

**قرار التثبيت النهائي في Phase 1:** اختيار (Java 25 + Boot 4.1.x) مبدئياً، وإلا (Java 21 + Boot 3.5.x) كحزمة بديلة كاملة — لا خلط عشوائي بين الخطوط دون smoke.

### 2.2 البيانات والترحيلات

| العنصر | الإصدار | ملاحظات |
|---|---|---|
| PostgreSQL | **17** (أحدث patch 17.x مثبت Phase 1) | مصدر الحقيقة الوحيد؛ PostGIS عليها |
| PostGIS | **3.5.x** — صورة Docker: `postgis/postgis:17-3.5` | الصورة الرسمية المجمعة PG17+PostGIS 3.5؛ تُثبَّت digest Phase 1. انظر [DATABASE_DESIGN.md](DATABASE_DESIGN.md) §3 |
| Hibernate | Boot-managed (يُدار عبر Spring Boot dependency management) | لا تثبيت يدوي لنسخة Hibernate؛ Hibernate Spatial للـ geometry |
| Flyway | Boot-managed (Flyway عبر Spring Boot) | ترحيلات مرقمة؛ `ddl-auto=update` ممنوع في prod — انظر [DATABASE_DESIGN.md](DATABASE_DESIGN.md) §9 |

### 2.3 الواجهة الأمامية وNode

| العنصر | الإصدار | ملاحظات |
|---|---|---|
| Next.js | **16.x** (أحدث patch مثبت Phase 1) | إطار الواجهة (SSR/CSR) لمنصات الأدوار المختلفة |
| React | **19.x** (مضمّن بـ Next — Next-bundled) | لا يُثبَّت React منفصلاً بمعزل عن Next |
| Node.js | **22 LTS** | **شرط: Node ≥ 20.9 مطلوب لـ Next.js 16**. Node 20 في نهاية عمره (EOL) في أبريل 2026 — **لا يُستخدم إطلاقاً (do NOT use)** |
| مدير الحزم | يُختار Phase 1 (npm/pnpm) بعد smoke الخادم المضيف | — |

### 2.4 خدمات مساعدة وتشغيل

| العنصر | الإصدار | الاستخدام |
|---|---|---|
| Redis | **7.x** | Cache + rate limiting فقط — **ليس مصدر مخزون** ([ADR-002](ADR/ADR-002-inventory-locking.md)) |
| MinIO | (آخر stable مثبت Phase 1) | تخزين كائنات S3-compatible للإيصالات وصور المنتجات — انظر [SECURITY_MODEL.md](SECURITY_MODEL.md) §6 |
| Nginx | (آخر stable مثبت Phase 1) | TLS + reverse proxy + حد معدل أولي |
| Docker Compose | (آخر stable مثبت Phase 1) | تشغيل محلي/خادم واحد MVP — **لا Kubernetes** ([ARCHITECTURE.md](ARCHITECTURE.md) §6) |

---

## 3. مصفوفة التوافق (Compatibility matrix)

| الزوج | متوافق؟ | شرط |
|---|---|---|
| Java 25 LTS × Spring Boot 4.1.x | ✅ مخطط | smoke Phase 1 ناجح |
| Java 21 LTS × Spring Boot 3.5.x | ✅ بديل | مسار fallback كامل |
| Java 21 LTS × Spring Boot 4.1.x | ⚠️ غير مخطط | لا يُفترض؛ يُفحص فقط عند الحاجة بـ smoke مستقل |
| Java 25 LTS × Spring Boot 4.2.0 | ❌ مؤجل لـ MVP | تجنب الإصدار الحديث جداً (Nov 2026) للإطلاق الأول |
| PostgreSQL 17 × PostGIS 3.5.x (`17-3.5`) | ✅ | صورة رسمية مجمعة |
| Hibernate Spatial × PostGIS geometry | ✅ | عبر Boot-managed Hibernate |
| Next.js 16.x × Node 22 LTS | ✅ | Node ≥20.9 شرط؛ 22 LTS موصى به |
| Next.js 16.x × Node 20 | ❌ ممنوع | Node 20 EOL Apr 2026 |
| Flyway × Spring Boot (managed) | ✅ | ترحيلات عند الإقلاع/البايبلاين |
| Spring Modulith × Boot 4.1.x | ⚠️ مشروط | تقييم في [ARCHITECTURE.md](ARCHITECTURE.md) §7 — smoke يقرر |

---

## 4. ما يُثبَّت في Phase 1 (Pinning — بعد Smoke Verification)

1. **إصدارات دقيقة:** نسخ patch كاملة لكل: Java runtime، Spring Boot، PostgreSQL، PostGIS، Next.js/React، Node، Redis، MinIO، Nginx — تُدوَّن في ملفات البناء/القفل (lockfiles) ووسوم Docker الصريحة.
2. **Digest الصور:** كل صورة Docker تُثبَّت بـ digest (sha256) لا بوسم متحرك وحده (مثل `latest` ممنوع).
3. **Smoke verification:** بناء وتشغيل تطبيق مرجعي فارغ (وحدتان + DB + PostGIS geometry + Flyway ترحيل واحد + Next.js صفحة واحدة تتصل بـ API) على الإصدارات المثبتة؛ الفشل في أي عنصر يُفعّل fallback المقابل (§2).
4. **سجل قرار:** نتيجة الفحص تُوثَّق بـ ADR صغير (Tech baseline) يغلق هذا التقرير.

> حتى اكتمال (3)، تُعامل كل الإصدارات أعلاه كـ **خطوط مخططة (planned lines)** لا إصدارات مثبتة حقيقة.

---

## 5. مخاطر التقنية الحافة (Bleeding edge)

| الخطر | التعامل |
|---|---|
| إصدارات حديثة جداً (مثل Boot 4.2.0 Nov 2026) مع عيوب مكتبات طرف ثالث | تجنبها في MVP؛ الترقية خطوة مدروسة منفصلة |
| Java 25 حديث نسبياً (Sep 2025) مع أدوات البناء والوكلاء | smoke شاملة في Phase 1؛ fallback جاهز (Java 21 + Boot 3.5.x) |
| وجود فرق إصدارات قسرية (forced versions) عبر transitive deps | حسمها بـ dependency management المركزي للـ Boot؛ ممنوع تثبيتات متفرقة |
| انجراف البيئات (dev مقابل prod) | pinning + digest (§4) والترحيلات حصراً بـ Flyway |

التفصيل في [RISK_REGISTER.md](RISK_REGISTER.md) R-08.

---

## 6. بدائل مردودة (Rejected alternatives)

| التقنية | سبب الرفض |
|---|---|
| ASP.NET / C# / EF Core | **ممنوع** — خارج نطاق قرار المنصة (Java/Spring معتمد) |
| NestJS / Prisma | **ممنوع** — خارج نطاق قرار المنصة (Next.js واجهة، Spring خلفية) |
| Node 20 لأي دور | EOL في أبريل 2026؛ يكسر شرط Next.js 16 (Node ≥20.9) أصلاً |
| Microservices / Kubernetes في MVP | تعقيد تشغيلي غير مبرر لفريق وحجم MVP — انظر [ADR-001](ADR/ADR-001-modular-monolith.md) |
| Hibernate `auto-update` في Prod | يهدد سلامة المخطط والترحيلات؛ ممنوع — انظر [DATABASE_DESIGN.md](DATABASE_DESIGN.md) §9 |

**روابط:** [ARCHITECTURE.md](ARCHITECTURE.md) (البنية على هذه التقنيات) · [DATABASE_DESIGN.md](DATABASE_DESIGN.md) (PostgreSQL/PostGIS/Flyway) · [RISK_REGISTER.md](RISK_REGISTER.md) R-08 · [SYSTEM_OVERVIEW.md](SYSTEM_OVERVIEW.md) (أي قرار مفتوح يؤثر على التقنية)
