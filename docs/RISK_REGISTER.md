# سجل المخاطر (Risk Register) — Sudan Agricultural Marketplace

> **مرحلة:** Phase 0 — سجل مخاطر أولي يُراجَع كل مرحلة. **الاحتمالية (Likelihood) والأثر (Impact):** منخفضة/متوسطة/عالية (Low/Medium/High) تقديرية Phase 0.
> **وثائق مرتبطة:** [SYSTEM_OVERVIEW.md](SYSTEM_OVERVIEW.md) (Q-xx) · [ARCHITECTURE.md](ARCHITECTURE.md) · [DATABASE_DESIGN.md](DATABASE_DESIGN.md) · [SECURITY_MODEL.md](SECURITY_MODEL.md) · [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md)

---

## 1. جدول المخاطر

| ID | الخطر (Risk) | الاحتمالية | الأثر | التخفيف (Mitigation) | مالك المرحلة (Owner phase) |
|---|---|---|---|---|---|
| R-01 | **عدم شرعية/وضوح نموذج الدفع والتسوية في السودان** — دفع يدوي وتسويات للبائعين ومتطلبات ترخيص/تشريع غير مؤكدة؛ ادعاءات escrow أو فوترة خاطئة قد تخالف القانون | عالية | عالٍ جداً | عدم افتراض أي تكامل قانوني/مالي — تحصيل قرار قانوني رسمي قبل الإطلاق (Q-02)؛ ممنوع ادعاء escrow أو احتجاز أموال ([ADR-004](ADR/ADR-004-payment-verification-manual.md))؛ مراجعة قانونية خارجية للنموذج المالي قبل أي صرف | Phase 0/Q-02 → Phase 1 gate |
| R-02 | **البيع الزائد (Overselling)** — طلبان متزامنان على آخر وحدة مخزون يزامنان البيع لطلبين | متوسطة | عالٍ | حجز ذري بقفل صف تشاؤمي (pessimistic row lock) في معاملة DB؛ Redis ليس مصدر الحقيقة ([ADR-002](ADR/ADR-002-inventory-locking.md))؛ اختبارات تزامن إلزامية Phase 1 | Phase 1 (inventory/orders) |
| R-03 | **أخطاء دفتر الأستاذ (Ledger errors)** — قيود غير متوازنة، مكررة، أو معدّلة بأثر رجعي تكسر التسويات والضرائب | متوسطة | عالٍ جداً | دفتر مزدوج القيد append-only؛ تصحيح بعكسيات فقط؛ فحص توازن ذري + مفتاح idempotency ([ADR-003](ADR/ADR-003-ledger-immutability.md))؛ أذونات DB تمنع UPDATE/DELETE | Phase 1 (ledger) — حوكمة مستمرة |
| R-04 | **احتيال البائعين (Seller fraud)** — بائع وهمي، منتجات غير موجودة، إيصالات مزورة | عالية | عالٍ | توثيق (KYC) بائع قبل النشر (Q-09)؛ تعليق فوري؛ اعتماد دفع يدوي قبل الشحن؛ تقييمات مرتبطة بتسليم مؤكد؛ سجل تدقيق ([SECURITY_MODEL.md](SECURITY_MODEL.md)) | Phase 1 (sellers/payments) |
| R-05 | **ضعف الاتصال/الكهرباء (Connectivity)** — إنترنت متقطع في منطقة الإطلاق يبطئ الطلبات/الرفع ويهدد الحجوزات | عالية | متوسط | صفحات خفيفة وتصميم يتحمل الانقطاع (إعادة محاولة آمنة بـ idempotency)؛ TTL حجز واضح (Q-08)؛ اختبار ميداني Dongola قبل التعميم | Phase 1 (frontend) + pilot |
| R-06 | **الموسمية الزراعية (Seasonality)** — تغير توافر/أسعار/جودة المنتجات عبر المواسم يربك فهارس المخزون والتوقعات | عالية | متوسط | إدارة توافر صريحة (published/unpublished) وربط المخزون بالمتجر الموسمي ؟؛ لا التزام كمية طويل الأجل في MVP؛ رصد موسمي في العمليات | Phase 1 (products/inventory) |
| R-07 | **متطلبات قانونية غير موثقة (Unverified legal requirements)** — ضرائب، تراخيص متجر إلكتروني، حماية مستهلك، بيانات: غير معروفة | عالية | عالٍ | قائمة Q-02/Q-12/Q-15/Q-16 مفتوحة رسمياً؛ لا إطلاق تجاري قبل اعتماد قانوني؛ لا ادعاءات امتثال في الواجهات | Phase 0/Q-02 → Phase 1 gate |
| R-08 | **تقنية bleeding-edge** — Boot 4.2.0 (Nov 2026) أو مكتبات على Java 25 حديثة تكسر الاستقرار | متوسطة | متوسط | اعتماد Boot 4.1.x لا 4.2.0 للإطلاق؛ Java 25 مع fallback كامل لJava 21+Boot 3.5.x عند فشل smoke ([TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md)) | Phase 1 (Baseline pinning) |
| R-09 | **اختراق عزل البائع (Seller isolation breach/IDOR)** — معرّف قابل للتخمين يكشف طلبات/بيانات بائع آخر | متوسطة | عالٍ جداً | فحص ملكية خادمي على كل مورد + تصفية seller_id خادمياً؛ اختبارات IDOR إلزامية ([SECURITY_MODEL.md](SECURITY_MODEL.md) §2.1)؛ UUID دفاع إضافي | Phase 1 (security) |
| R-10 | **إيصالات مزورة/مكررة (Forged/duplicate receipts)** — نفس الإيصال يُرفع لطلبين أو إيصال ملف ملعوب | عالية | عالٍ | مراجعة بشرية FINANCIAL_ADMIN فقط؛ ربط الإيصال بطلب ومبلغ؛ مفتاح idempotency؛ فحص نوع/حجم الملف وحفظ خاص ([SECURITY_MODEL.md](SECURITY_MODEL.md) §6)؛ رفض موثّق بسبب | Phase 1 (payments) |
| R-11 | **تسليم غير مؤكد (Unconfirmed delivery)** — تسويات تُصرف قبل استلام المشتري أو نزاع على الاستلام | متوسطة | عالٍ | آلية تأكيد تسليم مسبقة (Q-14) شرط لتوليد التسوية؛ تقييم بعد التسليم فقط؛ حالة shipment موثقة | Phase 1/2 (logistics) |
| R-12 | **انقطاع/تأخر مراجعة يدوية** — ازدحام FINANCIAL_ADMIN يجمّد الطلبات ويستنزف TTL المخزون | متوسطة | متوسط | SLA مراجعة (Q-13) وطوابير/تنبيهات عمر؛ TTL حجز مدروس (Q-08)؛ إشعارات تصعيد | Phase 1 (operations) |
| R-13 | **أسرار مسربة (Secret leakage)** — أسرار في git/مستودع أو لقطات شاشة | منخفضة | عالٍ جداً | أسرار خارج الكود (بيئة فقط)؛ تدوير عند الاشتباه؛ فصل بيئات ([SECURITY_MODEL.md](SECURITY_MODEL.md) §7)؛ فحص مستودع CI ؟ Phase 1 | Phase 1 (DevOps) |
| R-14 | **فقدان/تلف بيانات أو فشل خادم واحد** — نشر MVP على خادم واحد دون نسخ احتياطي | منخفضة | عالٍ | نسخ احتياطي مجدول لـ PostgreSQL + اختبار استعادة Phase 1؛ MinIO بـ replication/نسخ حسب الخادم المستضيف ؟ | Phase 1 (Ops) |
| R-15 | **انحراف حدود الوحدات (Modular erosion)** — وحدات تعتمد على جداول بعضها تدريجاً فتحول الـ monolith إلى وحش متشابك | متوسطة | متوسط | حزم صارمة + Spring Modulith/ArchUnit checks CI؛ الفحص المعماري الشرطي Phase 1 ([ARCHITECTURE.md](ARCHITECTURE.md) §7) | Phase 1 (Architecture) |
| R-16 | **تغير أسعار صرف/تضخم (FX/inflation)** — مبالغ مثبتة بالطلب تتأثر قبل مراجعة الإيصال/التسوية (عملة متقلبة) | متوسطة | متوسط | تثبيت مبلغ الطلب لحظة التأكيد (snapshot)؛ عملة صريحة لكل قيد/طلب؛ سياسة أسعار عند تغير جوهري — قرار تجاري Phase 1 | Phase 1 (orders/payments) |

---

## 2. ملاحظات الحوكمة

- المخاطر R-01 و R-07 **حرجة للإطلاق التجاري**: لا إطلاق مدفوعات حقيقي قبل إغلاق Q-02 (قانوني) و Q-03 (بنكي). تصميم Phase 0 يفترضهما مفتوحين عمداً.
- يُراجَع هذا السجل عند كل انتقال مرحلة (Phase gate) وبعد كل حادثة — تُضاف صفوف جديدة بنفس الأعمدة ولا تُحذف الصفوف القديمة (تُعلَّم مغلقة مع السبب).
- مالك كل خطر مسؤول عن تحديث التخفيف ورفع الاحتمالية/الأثر عند ظهور أدلة مخالفة.

**روابط:** [SYSTEM_OVERVIEW.md](SYSTEM_OVERVIEW.md) §7 (القرارات المفتوحة Q-01…Q-17) · [SECURITY_MODEL.md](SECURITY_MODEL.md) · [ADR/ADR-002-inventory-locking.md](ADR/ADR-002-inventory-locking.md) · [ADR/ADR-003-ledger-immutability.md](ADR/ADR-003-ledger-immutability.md) · [ADR/ADR-004-payment-verification-manual.md](ADR/ADR-004-payment-verification-manual.md) · [TECHNOLOGY_COMPATIBILITY_REPORT.md](TECHNOLOGY_COMPATIBILITY_REPORT.md)
