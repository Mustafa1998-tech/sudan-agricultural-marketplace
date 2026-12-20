# E2E Test Scenarios — سيناريوهات اختبار شاملة (Playwright)

> Phase 0 — توثيق سيناريوهات فقط. **لم يُنفَّذ أي اختبار بعد**؛ التنفيذ يبدأ Phase 1+ بعد دوران التطبيق واعتماد القرارات المعلقة. الأدوات المقترحة: **Playwright** (UI + API assertions عبر `request` context) مع Seed/Fixtures لتهيئة البيانات وAssertions على DB عبر API إدارية للاختبار أو اتصال DB مخصص للبيئة الاختبارية.
>
> الكتالوجات المرجعية: [Button Actions Catalog](BUTTON_ACTIONS_CATALOG.md) · [Screen Catalog](SCREEN_CATALOG.md) · [Order State Machine](ORDER_STATE_MACHINE.md) · [Payment State Machine](PAYMENT_STATE_MACHINE.md) · [Inventory Workflow](INVENTORY_WORKFLOW.md) · [Exception Scenarios](EXCEPTION_SCENARIOS.md)

## A. Buyer Purchase — الشراء الأساسي (E2E-01)

- **Test ID:** E2E-01
- **Title:** مشترٍ يشتري منتج بائع واحد: سلة ← Checkout ← رفع إيصال ← اعتماد مالي ← تجهيز ← تسليم ← إتمام
- **Preconditions:** بائع `Approved` ومنتجه `Published` بكمية >= 2 وسعر صالح؛ مستخدم `BUYER` مسجل؛ لا طلبات مفتوحة له.
- **Test Data:** منتج مخزون كافٍ؛ بيانات عنوان كاملة؛ إيصال تجريبي (مبلغ مطابق، مرجع وحيد).
- **Steps:**
  1. دخول كـ BUYER، تصفح المنتج، إضافة 2 إلى السلة (لا حجز بعد).
  2. Checkout بنفس Idempotency-Key مرتين (نقر مزدوج محاكى) — EXC-06.
  3. رفع إيصال كمبيوتر/ملف تجريبي (PDF/صورة) بالمبلغ الإجمالي.
  4. دخول كـ FINANCIAL_ADMIN، مراجعة، اعتماد Verified.
  5. دخول كـ SELLER: Accept (إن لم يحدث قبله) — ملاحظة: الترتيب الفعلي Pending→Accepted→AwaitingPayment قبل الرفع؛ التجهيز بعد Paid.
  6. SELLER: Preparing ← ReadyForDelivery ← InDelivery. BUYER: تأكيد الاستلام.
- **Expected UI:** رسالة نجاح طلب برقم Parent؛ حالة طلب تتقدم مرحلياً؛ إشعارات In-App مطابقة (N-07,N-10,N-12,N-17).
- **API Assertions:** `POST /checkout` الثاني يعيد نفس `parent_id` (200)؛ حالات Seller Order تتبع المسار القانوني؛ `GET payment` = Verified بعد اعتماد FINANCIAL_ADMIN؛ أي انتقال قفز = 409.
- **DB Assertions:** Parent واحد وSeller Order واحد؛ `reserved=0, sold=2, total` ثابت؛ Ledger متوازن ومجموع التخصيص = إجمالي Parent؛ Audit events كاملة بالترتيب.

## B. Multi-Vendor — ثلاثة بائعين (E2E-02)

- **Test ID:** E2E-02
- **Title:** شراء من 3 بائعين: Parent واحد + 3 Seller Orders وحالة مشتقة صحيحة
- **Preconditions:** ثلاثة بائعين Approved بمنتجات Published؛ BUYER جاهز.
- **Test Data:** منتج من كل بائع (كميات مختلفة)، عناوين/مرجع دفع وحيد على مستوى Parent.
- **Steps:**
  1. إضافة منتجات البائعين الثلاثة للسلة؛ Checkout واحد.
  2. قبول اثنين ورفض الثالث بسبب (سيناريو تجريبي لاشتقاق جزئي Q-01/Q-02).
  3. إكمال القبول الباقي، رفع إيصال بكامل المبلغ، اعتماد FINANCIAL_ADMIN.
  4. البائعان المقبولان: تجهيز حتى إتمام أحدهما على الأقل.
- **Expected UI:** طلب Parent واحد بسطرين فرعيين ناجحين وواحد مرفوض (السبب ظاهر)؛ الإجمالي المعروض واضح.
- **API Assertions:** Parent واحد مرتبط بـ 3 Seller Orders؛ الحالات الفرعية مستقلة؛ Parent Status حسب قاعدة الاشتقاق المعتمدة (Q-01/Q-02 تُوثَّق في الاختبار كتوقع صريح عند اعتمادها).
- **DB Assertions:** 3 Seller Orders + بنود؛ حجز كل بائع مستقل؛ تحرير حجز المرفوض فقط؛ تخصيصات الدفع الثلاثة مجموعها إجمالي Parent.

## C. Seller Workflow — دورة البائع (E2E-03)

- **Test ID:** E2E-03
- **Title:** بائع يقبل طلباً ويجهز ويسلم؛ وطلب آخر يرفض بسبب — أثر المخزون والإشعارات
- **Preconditions:** BUYER لديه طلبان (أو طلبان فرعيان) في `Pending`/`AwaitingPayment→Paid` لبائع معتمد واحد.
- **Test Data:** سببا رفض من Catalog؛ مرجع تسليم تجريبي.
- **Steps:**
  1. Seller يرفض الفرعي الأول بسبب محدد ← يتحقق أثره.
  2. Seller يقبل الثاني ويتقدم حتى InDelivery؛ محاولة قبول/تجهيز من بائع آخر (حساب ثانٍ) يجب أن تفشل.
  3. BUYER يؤكد الاستلام.
- **Expected UI:** أزرار البائع صحيحة الحالة؛ رسائل الرفض/القبول؛ إشعارات الطرفين.
- **API Assertions:** رفض دون سبب = `ERR_VALIDATION`; تدخل بائع غريب = `ERR_FORBIDDEN` (403); انتقالات خاطئة = 409.
- **DB Assertions:** تحرير مخزون المرفوض فقط؛ الثاني `reserved→sold`؛ Audit `SELLER_ORDER_REJECTED/ACCEPTED`, `ORDER_COMPLETED`.

## D. Inventory Concurrency — آخر وحدة (E2E-04)

- **Test ID:** E2E-04
- **Title:** مشتريان يتنافسان على آخر وحدة: واحد ينجح والآخر `ERR_OUT_OF_STOCK`
- **Preconditions:** منتج `available=1` (total=1,reserved=0,sold=0) لـ BUYER-A وBUYER-B.
- **Test Data:** جلسات متصفح منفصلة/حسابان؛ طلبات Checkout متزامنة (Playwright parallel contexts).
- **Steps:**
  1. تشغيل Checkout لكليهما in parallel بمنتج آخر وحدة.
  2. جمع المخرجات؛ إعادة المحاولة الخاسرة بعد انتهاء حجز الفائز (مبسطة: تحقق الحالة الخاسرة أولاً).
- **Expected UI:** فائز يرى "تم استلام الطلب"، خاسر يرى "الكمية غير متوفرة" دون عنصر حجز وهمي.
- **API Assertions:** واحد `201/200` بحجز؛ الثاني `409 ERR_OUT_OF_STOCK`؛ لا Deadlock يعلّق (timeout محدد).
- **DB Assertions:** `reserved=1, available=0`؛ Reservation Active واحد فقط؛ لا تجاوز `reserved+sold <= total` (CHECK لم يُخترق)؛ Audit تنافس مسجّل.

## E. Payment Verification — اعتماد ورفض إيصال (E2E-05)

- **Test ID:** E2E-05
- **Title:** FINANCIAL_ADMIN يعتمد إيصالاً صحيحاً ويرفض إيصالاً خاطئاً؛ المشتري يعيد الرفع
- **Preconditions:** Parent في `AwaitingPayment` لكل مسار (طلبان منفصلان A/B).
- **Test Data:** إيصال صحيح (A)؛ إيصال بمبلغ خاطئ (B)؛ مرجعا دفع وحيدان.
- **Steps:**
  1. (A) رفع صحيح ← FINANCIAL_ADMIN يعتمد ← تحقق Paid.
  2. (B) رفع بمبلغ خاطئ ← FINANCIAL_ADMIN يرفض بسبب AMOUNT_MISMATCH ← المشتري يعيد رفعاً مصححاً ← اعتماد ثانٍ.
  3. محاولة اعتماد من SELLER/OPERATIONS_ADMIN يجب أن تُرفض.
- **Expected UI:** أزرار اعتماد/رفض مالية فقط؛ رسالة الرفض للمشتري بسبب واضح؛ زر إعادة رفع ظاهر بعد الرفض.
- **API Assertions:** اعتماد غير مالي = 403؛ أول PendingVerification ثانٍ متزامن = 409؛ مرجع مكرر = `ERR_DUPLICATE_REFERENCE`.
- **DB Assertions:** Ledger فقط عند Verified (لا قيود عند الرفع/الرفض)؛ سلسلة Attempts محفوظة (رفض B الأول ظاهر تاريخياً)؛ Seller Orders لم تتقدم قبل Verified.

## F. Settlement — تسوية بائع (E2E-06)

- **Test ID:** E2E-06
- **Title:** بائع يطلب تسوية على طلبات مكتملة، المالية تعتمد وتحول وتُغلق بمرجع
- **Preconditions:** بائع لديه طلبات `Completed` غير مسوّاة (Ledger Seller Payable موجود) وطلب Disputed مفتوح مستبعد.
- **Test Data:** مرجع تحويل وحيد؛ وسيلة تحويل من Catalog المعتمد (Q-13).
- **Steps:**
  1. SELLER ينشئ طلب تسوية ويتحقق من Eligible المعروض (المكتمل ناقص العمولة Q-08 ناقص المتنازع).
  2. FINANCIAL_ADMIN يستلم UnderReview ثم Approved.
  3. FINANCIAL_ADMIN: بدء Processing ثم تسجيل مرجع وMethod وإغلاق Completed.
  4. محاولة إغلاق ثانٍ بنفس المرجع يجب أن تفشل.
- **Expected UI:** تفصيل التجميع قابل للمراجعة قبل التأكيد؛ إشعارات N-21..N-24؛ الحالة تنتقل مرحلياً.
- **API Assertions:** Eligible لا يشمل Disputed أو طلباً مسوّى سابقاً؛ مرجع مكرر = 409؛ إغلاق بلا مرجع = `ERR_VALIDATION`.
- **DB Assertions:** قيود التسوية متوازنة (Dr Payables/ Cr Out)؛ الطلبات المشمولة موسومة مسوّاة مرة واحدة؛ Audit كامل.

## G. Authorization — وصول غير مصرح (E2E-07)

- **Test ID:** E2E-07
- **Title:** بائع يحاول فتح/تعديل طلب بائع آخر عبر API مباشرة (تجاوز UI)
- **Preconditions:** Seller-A وSeller-B معتمدان؛ Seller Order مملوك لـ B.
- **Test Data:** معرفات الطلب الفرعي لـ B؛ ترويسات مصادقة A.
- **Steps:**
  1. `GET /seller-orders/{id-B}` بجلسة A.
  2. محاولة `POST .../accept` و`.../preparing` على طلب B بجلسة A.
  3. محاولة اعتماد دفع كـ SELLER (نفس صفحة E-3) للتحقق العابر.
- **Expected UI:** (لا واجهة A تظهر طلب B أصلاً)؛ أي رابط مخترع يعطي صفحة رفض/غير موجود (حسب سياسة كشف الوجود Phase 1).
- **API Assertions:** الكل `403 ERR_FORBIDDEN` (أو 404 غير كاشف إن اعتُمد)؛ صفر تغيير حالة.
- **DB Assertions:** حالة طلب B لم تتغير؛ Audit محاولة وصول مرفوضة مسجّلة.

## H. Product Moderation — رفض وإعادة إرسال منتج (E2E-08)

- **Test ID:** E2E-08
- **Title:** بائع يرسل منتجاً ناقصاً، OPS يرفض بسبب، البائع يصحح ويعيد الإرسال فيُعتمد ويُنشر
- **Preconditions:** SELLER Approved؛ منتج Draft جديد.
- **Test Data:** منتج دون صورة/بسعر ناقص (حسب Q-12 عند اعتمادها).
- **Steps:**
  1. إرسال Draft للمراجعة (Submitted ← UnderReview).
  2. OPERATIONS_ADMIN يرفض بسبب محدد ← SELLER يرى السبب ويصحح ← إعادة إرسال ← اعتماد ← نشر.
  3. BUYER يرى المنتج في الكتالوج بعد النشر فقط (لا قبله).
- **Expected UI:** شارة حالة المنتج في لوحة البائع؛ رسالة سبب الرفض قابلة للتنفيذ؛ المنتج غائب عن المتجر قبل Published.
- **API Assertions:** نشر قبل Approved = 409/403؛ إرسال ناقص = ERR_VALIDATION؛ اعتماد من SELLER نفسه = 403.
- **DB Assertions:** سلسلة حالات + سجل رفض محفوظ؛ `published_at` بعد الاعتماد فقط.

## I. Reservation Expiry — انتهاء الحجز (E2E-09)

- **Test ID:** E2E-09
- **Title:** حجز قصير الأمد في بيئة الاختبار ينتهي فيُحرَّر المخزون ويُلغى الطلب المرتبط
- **Preconditions:** مدة حجز اختبارية قصيرة مهيأة عبر Config بيئة الاختبار (لا القيمة الإنتاجية Q-04)؛ منتج بكمية 1.
- **Test Data:** مهلة ثوانٍ معدودة للاختبار؛ Job انتهاء يعمل بدفعات.
- **Steps:**
  1. BUYER-A يبدأ Checkout (حجز) ولا يدفع.
  2. انتظار انتهاء المهلة + تشغيل/انتظار الـ Job.
  3. BUYER-B يحاول شراء نفس الوحدة.
- **Expected UI:** A يرى إشعار انتهاء (N-20) وطلباً ملغى بسبب الانتهاء؛ B ينجح بعد التحرير.
- **API Assertions:** Checkout B قبل الانتهاء كان سيفشل (إن قيس) وبعد الانتهاء ينجح؛ إعادة تشغيل Job لا تغيّر شيئاً (Idempotent).
- **DB Assertions:** Reservation = Expired؛ `reserved` عاد 0 ثم حجز B بـ 1 عند شرائه؛ Audit `RESERVATION_EXPIRED` مرة واحدة.

## J. Separation of Duties — فصل المالية عن التشغيل (E2E-10)

- **Test ID:** E2E-10
- **Title:** OPERATIONS_ADMIN لا يعتمد دفعاً/تسوية؛ FINANCIAL_ADMIN لا يعتمد بائعاً/منتجاً
- **Preconditions:** حسابات مخصصة لكل دور؛ كيانان قيد المراجعة (إيصال في PendingVerification، منتج في UnderReview).
- **Test Data:** معرفات الكيانين؛ جلسات OPS وFINANCE.
- **Steps:**
  1. كـ OPERATIONS_ADMIN حاول اعتماد الإيصال (API) — يجب 403.
  2. كـ FINANCIAL_ADMIN حاول اعتماد المنتج/البائع (API) — يجب 403.
  3. نفّذ كلاً بدوره الصحيح وتأكد من النجاح.
- **Expected UI:** أزرار الدور الخاطئ غير ظاهرة أصلاً في الواجهة (الحماية بعمق Defense in Depth أعمق من الإخفاء: الـ API يرفض).
- **API Assertions:** تبادل الصلاحيات العابر = 403 في كلتي الحالتين؛ التنفيذ بالدور الصحيح = 200.
- **DB Assertions:** لا انتقال حالة بدور خاطئ؛ Audit رفض الصلاحية مسجّل.

## ملاحظات تنفيذ (Phase 1+)

- الأدوات: Playwright للمتصفح وطلبات API؛ Seed fixtures معزولة لكل اختبار؛ تنظيف DB بين المجموعات (Transactions/Truncate للاختبار فقط).
- الاختبارات التي تعتمد قرارات مفتوحة (Q-01/Q-02 اشتقاق Parent، Q-04 مدة الحجز، Q-08 العمولة، Q-12 حقول الاعتدال، Q-14 النزاع) تُكتب كتوقعات صريحة وسيُحدَّث عند اعتماد القرار — لا تُنفَّذ كافتراضات صامتة.
- لم يُنفَّذ أيٌّ من هذه السيناريوهات في Phase 0؛ هذا المستند هو خطة QA التعاقدية للتطوير اللاحق.

## روابط

- [Button Actions Catalog](BUTTON_ACTIONS_CATALOG.md) — أفعال الأزرار المتوقع اختبارها في كل خطوة UI.
- [Screen Catalog](SCREEN_CATALOG.md) — الشاشات والتنقلات المستهدفة.
- بقية المستندات: [Order](ORDER_STATE_MACHINE.md) · [Payment](PAYMENT_STATE_MACHINE.md) · [Inventory](INVENTORY_WORKFLOW.md) · [Exceptions](EXCEPTION_SCENARIOS.md)
