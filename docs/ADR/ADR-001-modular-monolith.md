# ADR-001: Modular Monolith لـ MVP (بدون microservices/Kubernetes)

| البند | القيمة |
|---|---|
| **الحالة (Status)** | **Proposed** (Phase 0) — يُعتمد رسمياً عند بدء Phase 1 |
| التاريخ | Dec 2026 (Phase 0) |
| صانع القرار | كبير المعماريين (Enterprise Architect) — Phase 0 |
| وثائق مرتبطة | [ARCHITECTURE.md](../ARCHITECTURE.md) · [SYSTEM_OVERVIEW.md](../SYSTEM_OVERVIEW.md) · [TECHNOLOGY_COMPATIBILITY_REPORT.md](../TECHNOLOGY_COMPATIBILITY_REPORT.md) |

---

## السياق (Context)

المنصة (Sudan Agricultural Marketplace) سوق زراعي متعدد البائعين بإطلاق أول محدود جغرافياً (Dongola/Northern State — انظر Q-01 في [SYSTEM_OVERVIEW.md](../SYSTEM_OVERVIEW.md)) وبفريق إنمائي وتشغيلي صغير. النطاقات المطلوبة في MVP تشمل 20 وحدة مجال (identity … audit) مع اتساق قوي بين orders/inventory/payments/ledger (حجز مخزون، تحقق يدوي، قيود مالية).

الأسئلة المعمارية الحاكمة:

- هل نبدأ بـ microservices (خدمات مستقلة) + Kubernetes (K8s) للمرونة المستقبلية؟
- أم نبدأ بـ modular monolith (تطبيق واحد بحدود وحدات صارمة) ونتحول لاحقاً عند ثبوت الحاجة؟

قوى مؤثرة: سرعة إطلاق، بساطة تشغيل واحدة (Docker Compose)، حاجة اتساق معاملات (con transactional consistency) عبر وحدات، قابلية اختبار الحدود، كلفة تشغيل/مراقبة.

---

## القرار (Decision)

**اعتماد Modular Monolith + API-First لـ MVP، ومنع microservices وKubernetes في MVP منعاً صريحاً.**

- تطبيق خلفي واحد (Spring Boot) يضم 20 وحدة + shared بملكية بيانات منفصلة وحدود صارمة ([ARCHITECTURE.md](../ARCHITECTURE.md) §4).
- الواجهة API-First: REST/OpenAPI، الواجهة الأمامية Next.js مستهلك منفصل.
- معاملات عابرة للوحدات داخل العملية نفسها (+ Transactional Outbox للأحداث غير المتزامنة) بدل معاملات موزعة/distributed transactions.
- نشر Docker Compose خلف Nginx؛ **لا K8s**. أي انتقال للـ microservices يتطلب ADR جديد بدليل تشغيلي/حجمي.
- تقييم Spring Modulith ليس شرطاً تعاقدياً: يُدرس Phase 1 (§7 من [ARCHITECTURE.md](../ARCHITECTURE.md)) مع fallback (حزم + ArchUnit) مقبول.

---

## العواقب (Consequences)

### إيجابية

- **سرعة MVP:** بناء ونشر وحدة واحدة، معاملات ذرية محلية (DB واحدة) تضمن اتساق الأوامر/المخزون/الدفع دون sagas.
- **تشغيل بسيط:** Docker Compose واحد، مراقبة/سجلات موحدة، لا شبكة خدمات ولا اكتشاف خدمات (service discovery).
- **حدود واضحة مبكراً:** فصل الوحدات يجهز أي فصل مستقبلي (strangler) دون إعادة كتابة أعمال.
- **كلفة أقل:** خادم واحد أو اثنان يكفيان لـ MVP جغرافياً محدود.

### سلبية/مخاطر وقيود

- **قابلية توسع أفقية محدودة:** النسخ المتعددة من التطبيق ممكنة أفقياً لكن وحدات ثقيلة (بحث/إشعارات) قد تحتاج فصلاً لاحقاً — يُدار بـ worker منفصل/فصل وحدات لاحقاً.
- **خطر تآكل الحدود (modular erosion):** وحدات قد تعتمد على جداول بعضها إن لم تفرض القيود آلياً — يُخفف بـ Modulith/ArchUnit في CI (R-15 في [RISK_REGISTER.md](../RISK_REGISTER.md)).
- **نقطة فشل واحدة:** التطبيق الواحد فشله شامل — يُخفف بنسخ/احتياطي (R-14).

### التزامات مترتبة

- ممنوع إضافة انقسامات موزعة (message broker، K8s manifests) قبل ADR لاحق.
- كل وحدة تُبنى بملكية بياناتها من أول يوم — لا اختصارات جداول مشتركة.

---

## البدائل (Alternatives)

| البديل | لماذا رُفض لـ MVP |
|---|---|
| Microservices من اليوم الأول | تعقيد معاملات موزعة (sagas/اتساق نهائي) وفريق صغير ونطاق جغرافي ضيق — كلفة بلا عائد؛ يزيد خطر R-02/R-03 |
| Monolith تقليدي بلا حدود وحدات | اقتران شديد يجعل الفصل اللاحق صعباً ومخاطرة عودة لكود وحشي؛ يفقد مزايا الوحدانية |
| Kubernetes من اليوم الأول | تعقيد تشغيلي (ingress، تخزين، أسرار، مراقبة) بلا حجم يبرره؛ Docker Compose يكفي MVP |
| Serverless/FaaS خالص | قيود مزود واتصال خارجي في سياق Sudan، وعدم ملاءمة لمعاملات قوية طويلة نسبياً (مراجعة دفع يدوية) |

---

**حالة الاعتماد:** Proposed (Phase 0). عند الانتقال لـ Phase 1 تُراجع هذه الـ ADR وتُعتمد (Accepted) أو تُلغى بـ ADR لاحق.
