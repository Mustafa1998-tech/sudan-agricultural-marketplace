# كتالوج إجراءات الأزرار — Button Actions Catalog

> **المرحلة:** Phase 0 — توثيق فقط (Docs Only) | **التصميم:** Mobile-First، عربي RTL، المصطلحات الإنجليزية بين قوسين.
> **مراجع مرتبطة:** [Screen Catalog](SCREEN_CATALOG.md) · [Navigation Map](NAVIGATION_MAP.md) · [User Journey & Workflow Playbook](playbooks/USER_JOURNEY_AND_WORKFLOW_PLAYBOOK.md)
> **حالات مرجعية:** طلب البائع: `Pending, Accepted, Rejected, AwaitingPayment, Paid, Preparing, ReadyForDelivery, InDelivery, Completed, Cancelled, Refunded, Disputed`. الدفع: `Initiated, PendingVerification, Verified, Failed, Rejected, Expired, Refunded, PartiallyRefunded` (عند الاعتماد — Q-02). **رفع الإيصال ≠ دفع موثّق.**
>
> **قراءة الجداول:** الأعمدة — ID، الإجراء (الشاشة)، التسمية عربي/إنجليزي، الأدوار، الظهور/التفعيل، التأكيد، API، بيانات الطلب، التحقق (ملاحظات)، النجاح/الفشل/التنقل، التدقيق، الاختبار. كل إجراء مُعرَّف حتى لو كان تحويل حالة نظامياً (020/021).

## 1. المصادقة والملف (Auth & Profile)

| ID | الإجراء (الشاشة) | التسمية AR/EN | الأدوار | الظهور/التفعيل | تأكيد | API | بيانات الطلب | التحقق (ملاحظات) | النجاح/الفشل/التنقل | التدقيق | الاختبار |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ACT-001 | Register (AUTH-01) | إنشاء حساب / Register | GUEST | لغير المسجل؛ معطّل أثناء الإرسال | لا | `POST /api/v1/auth/register` | name, phone, email?, password | تكرار معرّف، قوة كلمة مرور، قبول شروط، OTP إن اعتُمد (Q-06) | نجاح→AUTH-04 أو returnUrl؛ فشل→أخطاء حقلية | `USER_REGISTERED` | تسجيل/تكرار/ضعف كلمة (J-02) |
| ACT-002 | Login (AUTH-02) | تسجيل الدخول / Login | أي مسجل | دائماً لغير المسجل | لا | `POST /api/v1/auth/login` | identifier, password, returnUrl? | returnUrl داخلي فقط؛ حد محاولات (يُؤكَّد) | نجاح→لوحة الدور/returnUrl؛ فشل→رسالة عامة | `USER_LOGIN`/`USER_LOGIN_FAILED` | أدوار + returnUrl خبيث (J-03) |
| ACT-003 | Logout (الهيدر/قائمة الحساب) | تسجيل الخروج / Logout | أي مسجل | في قائمة الحساب دائماً | لا (اختياري) | `POST /api/v1/auth/logout` | — | إبطال جلسة خادمي | نجاح→PUB-01؛ فشل→يبقى + رسالة | `USER_LOGOUT` | خروج ثم رابط محمي |
| ACT-004 | CompleteBuyerProfile (AUTH-04) | إتمام الملف / Complete Profile | BUYER | عند نقص ملف أو من BUY-08 | لا | `PUT /api/v1/me/profile` + `POST /api/v1/me/addresses` | name, phone, address{...} | هاتف/عنوان افتراضي إلزاميان للشراء (Q-06/Q-12) | نجاح→إتمام/BUY-03؛ فشل→حقول مظللة | `BUYER_PROFILE_COMPLETED` | دون عنوان ممنوع شراء (J-04) |
| ACT-054 | RequestPasswordReset (AUTH-02) — `Phase 2` | استعادة كلمة المرور / Forgot Password | GUEST/مسجل | رابط ثانوي إن بُني | لا | `POST /api/v1/auth/password-reset/request` | identifier | كشف وجود حساب ممنوع؛ رمز بمهلة | نجاح→رسالة محايدة؛ فشل→نفس الرسالة | `PASSWORD_RESET_REQUESTED` | بريد موجود/غير موجود بنفس الرد |
| ACT-032 | SaveAddress (AUTH-04/BUY-08) | حفظ العنوان / Save Address | BUYER | في نموذج عنوان | لا | `POST/PUT /api/v1/me/addresses` | city, district, details, phone | حقول إلزامية؛ ملكية العنوان | نجاح→قائمة محدثة؛ فشل→حقلي | `ADDRESS_CREATED/UPDATED` | إضافة/تعديل (J-04) |
| ACT-033 | SetDefaultAddress (BUY-08) | تعيين كافتراضي / Set Default | BUYER | على عناوين غير الافتراضي | لا | `POST /api/v1/me/addresses/{id}/set-default` | — | افتراضي واحد فقط | نجاح→شارات محدثة؛ فشل→عام | `ADDRESS_DEFAULT_SET` | تعيين بديل |

## 2. الشراء والسلة والدفع (Buyer / Cart / Payment)

| ID | الإجراء (الشاشة) | التسمية AR/EN | الأدوار | الظهور/التفعيل | تأكيد | API | بيانات الطلب | التحقق (ملاحظات) | النجاح/الفشل/التنقل | التدقيق | الاختبار |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ACT-031 | SearchAndFilter (PUB-01/02/03) | بحث وتصفية / Search & Filter | الكل | شريط بحث ومرشحات دائماً | لا | `GET /api/v1/products?...` | q, categoryId, sellerId, price range, sort, page | قيم معروفة؛ نتائج منشورة فقط | نجاح→PUB-03؛ فارغ→حالة فارغة+مسح | — | بحث/فرز/بلا نتائج (J-06) |
| ACT-005 | AddToCart (PUB-04) | أضف إلى السلة / Add to Cart | BUYER (+GUEST→AUTH-02) | منتج منشور ومتاح | لا | `POST /api/v1/cart/items` | productId, qty | qty ضمن المتاح؛ السعر خادمي؛ منتج غير موقوف | نجاح→Toast/BUY-02؛ فشل→توفر/دخول | `CART_ITEM_ADDED`* | فوق المخزون/موقوف (J-05) |
| ACT-006 | UpdateCartQty (BUY-02) | تحديث الكمية / Update Quantity | BUYER مالك السلة | ± لكل عنصر صالح | لا | `PUT /api/v1/cart/items/{itemId}` | qty | ضمن المتاح والحد الأدنى؛ حجز لا يُفترض (Q-09) | نجاح→إجماليات محدثة؛ فشل→تنبيه توفر | `CART_ITEM_UPDATED`* | زيادة فوق متاح |
| ACT-007 | RemoveFromCart (BUY-02) | إزالة / Remove | BUYER | لكل عنصر | تأكيد خفيف/تراجع فوري | `DELETE /api/v1/cart/items/{itemId}` | — | ملكية العنصر | نجاح→حذف+إجمالي؛ فشل→يبقى | `CART_ITEM_REMOVED`* | حذف/سلة فارغة |
| ACT-008 | CreateOrder (BUY-03) | تأكيد الطلب / Place Order (Checkout) | BUYER | سلة صالحة + عنوان افتراضي | نعم (ملخص تأكيد) | `POST /api/v1/orders` | addressId, notes?, Idempotency-Key | ذرّي؛ أسعار/مخزون لحظيان؛ لا سعر من العميل؛ Q-03/Q-09 | نجاح→BUY-04/BUY-06؛ فشل→فروقات مفصلة بلا إنشاء جزئي | `PARENT_ORDER_CREATED`, `SELLER_ORDER_CREATED` | مكرر/مخزون تغيّر (J-08) |
| ACT-009 | SubmitPaymentReceipt (BUY-04) | رفع إيصال الدفع / Submit Payment Receipt | BUYER مالك الطلب | طلب قابل للدفع ومبلغ مستحق؛ دفعة نشطة واحدة | لا | `POST /api/v1/payments/{paymentId}/receipt` | receiptFile, bank?, transferRef?, amount, date? (Q-04) | صورة صالحة؛ مبلغ شكلي؛ **لا Paid هنا**؛ مهلة (Q-04) | نجاح→`PendingVerification` في BUY-06؛ فشل→حقلي/صيغة | `PAYMENT_RECEIPT_SUBMITTED` | صورة تالفة/مكرر (J-10) |
| ACT-010 | CancelOrder (BUY-06) | إلغاء الطلب / Cancel Order | BUYER مالك (وOps بمسار نزاع) | قبل `Paid`/التجهيز حسب الآلة، بسبب | نعم | `POST /api/v1/seller-orders/{id}/cancel` | reason | حالة مسموحة فقط؛ تحرير حجز (Q-09)؛ بعد دفع موثّق يلزم استرداد/نزاع (Q-08) | نجاح→`Cancelled`؛ فشل→حالة غير قابلة | `ORDER_CANCELLED` | إلغاء مبكر/بعد Paid |
| ACT-011 | OpenDispute (BUY-06/SEL-08) | فتح نزاع/شكوى / Open Dispute | BUYER/SELLER طرف | على فرع قائم، بسبب وأدلة | نعم | `POST /api/v1/orders/{sellerOrderId}/disputes` | type, reason, evidence | فرع غير مغلق نهائياً (يُؤكَّد)؛ مهلة Q-08 | نجاح→`Disputed` وتجميد تسوية؛ فشل→رسالة | `DISPUTE_OPENED` | عدم استلام (J-28) |
| ACT-012 | ConfirmReceipt (BUY-06) | تأكيد الاستلام / Confirm Receipt | BUYER المستلم (افتراضي — Q-01) | فرع `InDelivery` فقط | نعم | `POST /api/v1/seller-orders/{id}/confirm-receipt` | — | حالة `InDelivery`؛ فاعل يُحسم Q-01 | نجاح→`Completed` و→BUY-07؛ فشل→اعتراض/نزاع بدلاً منه | `ORDER_COMPLETED` | فرع واحد من اثنين (J-13) |
| ACT-013 | SubmitReview (BUY-07) | إرسال التقييم / Submit Review | BUYER مالك | فرع `Completed` وغير مقيَّم (Q-11) | لا | `POST /api/v1/reviews` | sellerOrderId, rating, comment? | نجمة 1..5؛ منع تكرار؛ طلب حقيقي | نجاح→BUY-06 + ظهور عام؛ فشل→سبب | `REVIEW_SUBMITTED` | قبل اكتمال/مكرر (J-14) |

\* حدث تحليلي اختياري إن لم يُبنَ سجل تدقيق للسلة.

## 3. البائع: تسجيل ومنتجات ومخزون (Seller)

| ID | الإجراء (الشاشة) | التسمية AR/EN | الأدوار | الظهور/التفعيل | تأكيد | API | بيانات الطلب | التحقق (ملاحظات) | النجاح/الفشل/التنقل | التدقيق | الاختبار |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ACT-014 | RegisterSeller (SEL-02) | سجّل كائع / Register as Seller | مسجل متقدم | إن لم يوجد طلب بائع نشط | لا | `POST /api/v1/seller/onboarding` | businessInfo, contact | بيانات منشأة؛ منع تكرار نشط (Q-05) | نجاح→`PendingVerification`؛ فشل→نواقص | `SELLER_REGISTRATION_SUBMITTED` | كامل/مكرر (J-15) |
| ACT-015 | SubmitSellerVerification (SEL-02) | إرسال مستندات التحقق / Submit Verification | متقدم/Pending | مستندات مطلوبة مرفوعة شكلياً | لا | `POST /api/v1/seller/verification-documents` | documents[] | صيغ/أحجام؛ لائحة Q-05 | نجاح→قائمة OPS-02؛ فشل→ملف مرفوض شكلياً | `SELLER_VERIFICATION_SUBMITTED` | مستند ناقص |
| ACT-039 | ApproveSeller (OPS-02) | اعتماد البائع / Approve Seller | OPERATIONS_ADMIN | طلب `PendingVerification` | نعم | `POST /api/v1/admin/sellers/{id}/approve` | — | حالة Pending؛ فصل واجبات؛ اعتماد يمنح `SELLER` | نجاح→Active/SEL-01؛ فشل→حالة تغيّرت | `SELLER_APPROVED` | اعتماد (J-16) |
| ACT-040 | RejectSeller (OPS-02) | رفض البائع / Reject Seller | OPS | طلب Pending، سبب إلزامي | نعم | `POST /api/v1/admin/sellers/{id}/reject` | reason | سبب واضح؛ يسمح بإعادة تقديم | نجاح→AUTH-03 للبائع؛ فشل→بلا سبب ممنوع | `SELLER_REJECTED` | رفض نواقص |
| ACT-041 | SuspendSeller (OPS-02/ADM-01) | إيقاف البائع / Suspend Seller | OPS / PLATFORM_ADMIN | بائع نشط، سبب | نعم | `POST /api/v1/admin/sellers/{id}/suspend` | reason | سياسة أثر الإيقاف على منتجات/طلبات مفتوحة (تُؤكَّد) | نجاح→تعليق ونشر يُخفى؛ فشل→— | `SELLER_SUSPENDED` | إيقاف نشط |
| ACT-016 | CreateFarm (SEL-03) | إضافة مزرعة / Add Farm | SELLER نشط | من قائمة المزارع | لا | `POST /api/v1/seller/farms` | name, location, ... | ملكية؛ حقول نموذج المزرعة | نجاح→SEL-03 محدثة؛ فشل→حقلي | `FARM_CREATED` | إنشاء (J-17) |
| ACT-050 | UpdateFarm (SEL-03) | تعديل المزرعة / Edit Farm | SELLER مالك | لمزرعته | لا | `PUT /api/v1/seller/farms/{id}` | name, location, ... | ملكية؛ حذف مقيد إن ارتبطت منتجات (يُؤكَّد) | نجاح→تحديث؛ فشل→حقلي | `FARM_UPDATED` | تعديل/حذف مقيد |
| ACT-017 | CreateStore (SEL-04) | إنشاء المتجر / Create Store | SELLER نشط | إن لم يوجد متجر (افتراضياً) | لا | `POST /api/v1/seller/store` | name, description, logo? | اسم فريد؛ متجر واحد (يُؤكَّد) | نجاح→PUB-05؛ فشل→تكرار/حقلي | `STORE_CREATED` | إنشاء (J-18) |
| ACT-051 | UpdateStore (SEL-04) | تعديل المتجر / Edit Store | SELLER مالك | لمتجره | لا | `PUT /api/v1/seller/store` | name, description, logo? | محتوى سياسة؛ قد يلزم مراجعة (J-20) | نجاح→تحديث علني؛ فشل→حقلي | `STORE_UPDATED` | تعديل |
| ACT-018 | CreateProduct (SEL-06) | إنشاء منتج / Create Product | SELLER | من SEL-05 «جديد» | لا | `POST /api/v1/seller/products` | name, categoryId, desc, images, price, unit, qty, farm/store | سعر>0 تصنيف نشط مخزون≥0 (Q-09) | نجاح→مسودة SEL-05؛ فشل→حقلي | `PRODUCT_CREATED` | مسودة (J-19) |
| ACT-052 | UpdateProduct (SEL-06) | تعديل المنتج / Edit Product | SELLER مالك | لمنتجه | لا | `PUT /api/v1/seller/products/{id}` | حقول المنتج | ملكية؛ تعديل جوهري لمنشور قد يعيد المراجعة | نجاح→مسودة/حالة محدثة؛ فشل→حقلي | `PRODUCT_UPDATED` | تعديل منشور |
| ACT-019 | SubmitProductForReview (SEL-05/06) | إرسال للمراجعة / Submit for Review | SELLER مالك | مسودة مكتملة | لا | `POST /api/v1/seller/products/{id}/submit-review` | — | اكتمال كل الحقول/الصور (سياسة) | نجاح→`PendingReview`؛ فشل→نواقص | `PRODUCT_SUBMITTED_FOR_REVIEW` | إرسال ناقص |
| ACT-042 | ModerateApproveProduct (OPS-03) | اعتماد المنتج / Approve Product | OPERATIONS_ADMIN | منتج `PendingReview` | لا | `POST /api/v1/admin/products/{id}/approve` | — | حالة صالحة؛ **يُشغّل ACT-020** | نجاح→`Published`/PUB-04؛ فشل→حالة تغيّرت | `PRODUCT_APPROVED` | اعتماد (J-20) |
| ACT-043 | ModerateRejectProduct (OPS-03) | رفض المنتج / Reject Product | OPS | منتج Pending، سبب إلزامي | نعم | `POST /api/v1/admin/products/{id}/reject` | reason | سبب ظاهر للبائع | نجاح→مسودة مع سبب؛ فشل→بلا سبب ممنوع | `PRODUCT_REJECTED` | رفض ناقص بيانات |
| ACT-020 | PublishProduct (نظام — بلا زر) | نشر المنتج / Publish Product | SYSTEM عند اعتماد Ops | عند ACT-042 فقط | — | `POST /api/v1/admin/products/{id}/approve` (داخلياً يحوّل الحالة) | — | **البائع لا ينشر ذاتياً**؛ نشر = اعتماد إشراف | نجاح→ظهور PUB؛ فشل اعتماد→لا نشر | `PRODUCT_PUBLISHED` | لا نشر قبل اعتماد |
| ACT-021 | UnpublishProduct (نظام — بلا زر) | إلغاء نشر المنتج / Unpublish Product | SYSTEM عند تعليق/رفض/إيقاف بائع | عند ACT-022/043/041 | — | داخلي (حالة) | — | إخفاء عام + منع طلب جديد؛ طلبات قائمة بسياسة (تُؤكَّد) | نجاح→اختفاء من PUB؛ — | `PRODUCT_UNPUBLISHED` | تعليق يخفي فوراً |
| ACT-022 | SuspendProduct (OPS-03) | تعليق المنتج / Suspend Product | OPERATIONS_ADMIN | منتج `Published`، سبب | نعم | `POST /api/v1/admin/products/{id}/suspend` | reason | سبب إلزامي؛ **يُشغّل ACT-021** | نجاح→`Suspended`؛ فشل→حالة | `PRODUCT_SUSPENDED` | تعليق منشور (J-20) |
| ACT-023 | AdjustInventory (SEL-07) | ضبط المخزون / Adjust Inventory | SELLER مالك | منتجه، سبب إلزامي | لا | `POST /api/v1/seller/products/{id}/inventory/adjust` | newQty أو delta, reason | كمية ≥0؛ لا يحرّر محجوز طلبات (Q-09)؛ قيد قبل/بعد | نجاح→توفر محدث؛ فشل→سالب/تعارض | `INVENTORY_ADJUSTED` | سالب مرفوض (J-21) |

## 4. تنفيذ طلب البائع (Fulfillment)

| ID | الإجراء (الشاشة) | التسمية AR/EN | الأدوار | الظهور/التفعيل | تأكيد | API | بيانات الطلب | التحقق (ملاحظات) | النجاح/الفشل/التنقل | التدقيق | الاختبار |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ACT-024 | AcceptSellerOrder (SEL-08) | قبول الطلب / Accept Order | SELLER لفرعه | فرع `Pending` | لا | `POST /api/v1/seller/orders/{id}/accept` | — | ملكية فرع؛ حجز مخزون محتمل (A-02/Q-09) | نجاح→`Accepted`→مسار دفع؛ فشل→حالة | `SELLER_ORDER_ACCEPTED` | قبول (J-22) |
| ACT-025 | RejectSellerOrder (SEL-08) | رفض الطلب / Reject Order | SELLER لفرعه | فرع Pending، سبب (سياسة) | نعم | `POST /api/v1/seller/orders/{id}/reject` | reason? | تحرير حجز؛ تعديل مستحق الأم (Q-03) | نجاح→`Rejected`+إشعار مشتري؛ فشل→— | `SELLER_ORDER_REJECTED` | رفض فرع (J-09) |
| ACT-026 | MarkPreparing (SEL-08) | بدء التجهيز / Mark Preparing | SELLER | فرع `Paid` (موثّق) افتراضياً | لا | `POST /api/v1/seller/orders/{id}/preparing` | — | **لا تجهيز على إيصال غير موثّق** (افتراضي) | نجاح→`Preparing`؛ فشل→حالة/دفع | `SELLER_ORDER_PREPARING` | تجهيز قبل دفع مرفوض |
| ACT-027 | MarkReadyForDelivery (SEL-08) | جاهز للتسليم / Ready for Delivery | SELLER | فرع `Preparing` | لا | `POST /api/v1/seller/orders/{id}/ready` | — | انتقال وحيد مسموح من الآلة | نجاح→`ReadyForDelivery`؛ فشل→حالة | `SELLER_ORDER_READY` | مسار كامل |
| ACT-029 | MarkInDelivery (SEL-08) ⭐Q-01 | بدء التوصيل / Mark In Delivery | SELLER (افتراضي — **Q-01**) | فرع `ReadyForDelivery` | لا | `POST /api/v1/seller/orders/{id}/in-delivery` | courier? tracking? (يُؤكَّد) | الفاعل غير محسوم Q-01 (بائع/وسيط/مشترٍ) | نجاح→`InDelivery`؛ فشل→حالة | `SELLER_ORDER_IN_DELIVERY` | فاعل يُحسم Q-01 |
| ACT-030 | ConfirmDelivery (SEL-08) ⭐Q-01 | تأكيد التسليم / Confirm Delivery | SELLER/موسّط (افتراضي — **Q-01**) | فرع `InDelivery` | نعم | `POST /api/v1/seller/orders/{id}/confirm-delivery` | — | يختلف عن ACT-012 (تأكيد استلام المشتري)؛ أيهما يغلق الفرع؟ Q-01 | نجاح→جاهز لاكتمال J-13؛ فشل→نزاع بديل | `ORDER_DELIVERED` | تعارض ACT-012/030 يحسم Q-01 |

⭐ = الفاعل/المسار غير محسوم (Q-01) — لا يُبنى حتى يُقرَّر.

## 5. المالية والتسوية (Finance)

| ID | الإجراء (الشاشة) | التسمية AR/EN | الأدوار | الظهور/التفعيل | تأكيد | API | بيانات الطلب | التحقق (ملاحظات) | النجاح/الفشل/التنقل | التدقيق | الاختبار |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ACT-034 | VerifyPaymentApprove (FIN-02) | اعتماد الدفع / Approve Payment | FINANCIAL_ADMIN | دفعة `PendingVerification` | نعم | `POST /api/v1/admin/payments/{id}/verify` | decision=approve | تطابق إيصال/مبلغ/مرجع؛ **Finance وحده**؛ لا `Paid` دون `Verified` | نجاح→`Verified`+`Paid`+قيد دفتر؛ فشل→عدم تطابق | `PAYMENT_VERIFIED`, `LEDGER_ENTRY_POSTED` | اعتماد مطابق (J-11) |
| ACT-035 | VerifyPaymentReject (FIN-02) | رفض الدفع / Reject Payment | Finance | Pending، سبب إلزامي | نعم | `POST /api/v1/admin/payments/{id}/verify` | decision=reject, reason | سبب يصل للمشتري؛ مسار إعادة رفع (Q-04) | نجاح→`Rejected`؛ فشل→بلا سبب ممنوع | `PAYMENT_REJECTED` | رفض عدم تطابق |
| ACT-028 | RequestSettlement (SEL-10) | طلب التسوية / Request Settlement | SELLER | متاح ≥ حد أدنى (Q-10)، لا طلب نشط مكرر | نعم | `POST /api/v1/seller/settlements` | amount? (الكل افتراضي)، payoutInfo | ≤ متاح؛ بيانات صرف؛ لا سحب سالب | نجاح→طلب بانتظار FIN-05؛ فشل→حد/رصيد | `SETTLEMENT_REQUESTED` | فوق المتاح (J-24) |
| ACT-036 | ApproveSettlement (FIN-05) | اعتماد التسوية / Approve Settlement | FINANCIAL_ADMIN | طلب قيد المراجعة | نعم | `POST /api/v1/admin/settlements/{id}/approve` | — | مطابقة دفتر؛ إذن صرف ≠ صرف فعلي | نجاح→معتمدة بانتظار تنفيذ؛ فشل→تعارض دفتر | `SETTLEMENT_APPROVED` | اعتماد (J-24) |
| ACT-037 | RejectSettlement (FIN-05) | رفض التسوية / Reject Settlement | Finance | قيد المراجعة، سبب | نعم | `POST /api/v1/admin/settlements/{id}/reject` | reason | إعادة تجميد/إتاحة الرصيد | نجاح→مرفوضة+إشعار بائع؛ فشل→بلا سبب | `SETTLEMENT_REJECTED` | رفض |
| ACT-038 | ExecuteSettlement (FIN-05) | تنفيذ التسوية (تسجيل مرجع التحويل) / Execute Settlement | Finance | تسوية `Approved` فقط | نعم | `POST /api/v1/admin/settlements/{id}/execute` | transferReference, executedAt? | **مرجع التحويل إلزامي**؛ بعد تحويل خارجي فعلي حصراً | نجاح→`Executed` وخصم من المتاح؛ فشل→بلا مرجع ممنوع | `SETTLEMENT_EXECUTED` | بلا مرجع مرفوض (J-24) |
| ACT-053 | UpdateCommissionRate (ADM-04/FIN-04) | ضبط نسبة العمولة / Set Commission Rate | PLATFORM_ADMIN | إعدادات المنصة | نعم | `PUT /api/v1/admin/settings` | rate (افتراضي/تصنيف) | 0..100؛ يطبق على مكتملات لاحقة (Q-07) | نجاح→FIN-04 محدث؛ فشل→نطاق | `SETTINGS_UPDATED` | تغيير نسبة وأثره |
| ACT-055 | ExportReport (FIN-06/ADM-06) — `Phase 2` | تصدير تقرير / Export Report | FIN/PLATFORM | تقرير مُولَّد | لا | `GET /api/v1/admin/reports/...` | period, format | صلاحية تقرير؛ فترة صالحة | نجاح→ملف؛ فشل→فترة | `REPORT_EXPORTED` | تصدير فترة |

## 6. العمليات والمنصة (Ops / Platform)

| ID | الإجراء (الشاشة) | التسمية AR/EN | الأدوار | الظهور/التفعيل | تأكيد | API | بيانات الطلب | التحقق (ملاحظات) | النجاح/الفشل/التنقل | التدقيق | الاختبار |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ACT-044 | ResolveDispute (OPS-05) | حسم النزاع / Resolve Dispute | OPERATIONS_ADMIN (المالي: Finance) | قضية مفتوحة، نتيجة+سبب | نعم | `POST /api/v1/admin/disputes/{id}/resolve` | outcome, reason | نتيجة لصالح طرف/جزئي (Q-02/Q-08)؛ أثر مالي بقيد Finance | نجاح→إغلاق +`Refunded`/`PartiallyRefunded` إن تقرر؛ فشل→أدلة ناقصة | `DISPUTE_RESOLVED` | استرداد/رفض (J-28) |
| ACT-045 | ManageUserRole (ADM-01/02) | إدارة دور المستخدم / Manage User Role | PLATFORM_ADMIN | أي مستخدم (حماية آخر Platform) | نعم | `PUT /api/v1/admin/users/{id}/role` | role | دور من القائمة؛ منع إزالة آخر مدير؛ فصل FIN/Ops | نجاح→وصول محدث؛ فشل→آخر مدير | `USER_ROLE_CHANGED` | منح/سحب دور (J-27) |
| ACT-046 | SuspendUser (ADM-01) | تعليق المستخدم / Suspend User | PLATFORM_ADMIN | مستخدم نشط، سبب | نعم | `POST /api/v1/admin/users/{id}/suspend` | reason | أثر التعليق على الطلبات المفتوحة (يُؤكَّد) | نجاح→AUTH-03 للمستخدم؛ فشل→— | `USER_SUSPENDED` | تعليق |
| ACT-047 | ActivateUser (ADM-01) | تفعيل المستخدم / Activate User | PLATFORM_ADMIN | مستخدم موقوف | لا | `POST /api/v1/admin/users/{id}/activate` | — | حالة موقوفة فقط | نجاح→نشط؛ فشل→حالة | `USER_ACTIVATED` | تفعيل |
| ACT-048 | ManageCategory (ADM-03) | إدارة التصنيف / Manage Category | PLATFORM_ADMIN | إنشاء/تعديل/تعطيل | لا (حذف: نعم) | `POST/PUT /api/v1/admin/categories` | name, parentId?, order, active | اسم فريد؛ لا دورة؛ حذف مقيد بالمنتجات | نجاح→PUB-02 محدثة؛ فشل→تكرار | `CATEGORY_CREATED/UPDATED` | إنشاء/تعطيل (J-27) |
| ACT-049 | UpdatePlatformSettings (ADM-04) | إعدادات المنصة / Platform Settings | PLATFORM_ADMIN | قسم إعدادات | نعم للحساس | `PUT /api/v1/admin/settings` | paymentInstructions?, deadlines?, limits?, commission? | نطاقات صالحة؛ تعليمات دفع رسمية (Q-04) | نجاح→تطبيق فوري؛ فشل→نطاق | `SETTINGS_UPDATED` | تغيير مهلة دفع |

## ملاحظات حاكمة (Governing Notes)

1. **النشر (Publish):** لا يوجد زر نشر للبائع — `ACT-020` تحويل نظامي عند اعتماد Ops (`ACT-042`)، والإلغاء `ACT-021` عند `ACT-022/043/041`.
2. **الدفع:** `ACT-009` (رفع إيصال) لا يغيّر شيئاً إلى `Paid`؛ وحده `ACT-034` (Finance) يفعل، مع قيد دفتر.
3. **التسوية فصل ثلاثي:** طلب البائع (`ACT-028`) ≠ اعتماد المالية (`ACT-036`) ≠ تنفيذ بمرجع تحويل (`ACT-038`).
4. **Q-01 مفتوح:** حدود `ACT-029/030` مقابل `ACT-012` — من يبدأ التوصيل ومن يغلق `Completed`؟
5. **Q-02 مفتوح:** `PartiallyRefunded` لا يُبنى زر/مسار له حتى الاعتماد؛ حالياً `Refunded` كامل فقط عبر `ACT-044`+Finance.
6. كل انتقال حالة يخضع لآلة الحالات خادمياً؛ إخفاء الزر بالواجهة ليس بديلاً عن تحقق الخادم.
