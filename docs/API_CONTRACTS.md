# عقود واجهة البرمجة (API Contracts) — Sudan Agricultural Marketplace

> **الحالة:** Phase 0 — وثيقة تصميم فقط (Design only)، لا يوجد أي كود تنفيذي (Implementation Code) في هذه المرحلة.
> **النطاق:** API-First REST — تُعرَّف العقود هنا أولًا، ويُبنى التنفيذ عليها في Phase 1.
> **اللغة:** العربية، مع المصطلحات الإنجليزية بين قوسين عند ورودها أول مرة.
> الروابط ذات الصلة: [ROLE_PERMISSION_MATRIX.md](./ROLE_PERMISSION_MATRIX.md) · [DEPLOYMENT_GUIDE.md](./DEPLOYMENT_GUIDE.md)

## 1. الأساس التقني المعتمد (Baseline)

| العنصر | القيمة المعتمدة |
|---|---|
| Backend | Java 25 LTS (مخطط Planned) / بديل احتياطي Java 21 LTS (Fallback) |
| Framework | Spring Boot 4.1.x — يُثبَّت الإصدار الدقيق (Pinned) في Phase 1 |
| Database | PostgreSQL 17 + PostGIS 3.5 |
| Migrations | Flyway |
| Frontend | Next.js 16.x + Node.js 22 LTS |
| Cache / Queue | Redis |
| Object Storage | MinIO (لقطات/صور وإيصالات الدفع Payment Receipts) |
| Reverse Proxy | Nginx |

## 2. مبادئ عامة (General Principles)

| # | المبدأ | الشرح |
|---|---|---|
| 1 | RESTful Resources | الموارد (Resources) واضحة وقابلة للتنبؤ: `/orders`، `/products` … |
| 2 | JSON فقط | `Content-Type: application/json` للطلبات والردود، ما عدا رفع الإيصالات (Multipart) |
| 3 | معرّفات (IDs) | UUID أو معرّف رقمي متسلسل — **قرار مفتوح Q-API-01** |
| 4 | التواريخ | ISO 8601 مع المنطقة الزمنية (مثال: `2026-12-20T10:00:00Z`) |
| 5 | المبالغ (Money) | الجنيه السوداني (SDG) — تمثيل المبلغ (أعداد صحيحة بأدنى وحدة أم كسور عشرية) **قرار مفتوح Q-API-02** |
| 6 | المصادقة (Authentication) | Bearer Token في ترويسة (Header) `Authorization` — آلية إصدار/تجديد الرموز **قرار مفتوح Q-API-03** |
| 7 | أمان النقل | HTTPS إجباري في البيئات غير المحلية |
| 8 | لا بيانات بطاقات (No Card Data) | لا تُجمع ولا تُخزَّن أي بيانات بطاقات ائتمانية في المنصة إطلاقًا |
| 9 | لا ادعاء ضمان (No Escrow Claim) | لا توجد Stripe/PayPal ولا خدمة الضمان الوسيط (Escrow) — الدفع يدوي بالتحقق من الإيصال فقط (انظر الوحدة 11) |

## 3. إصدار الواجهة (Versioning)

- جميع المسارات تحت البادئة: **`/api/v1`** (مثل: `POST /api/v1/orders`).
- تغييرات جافقة (Breaking Changes): إصدار جديد `/api/v2`، وتبقى النسخة القديمة عاملة لفترة إلغال معلنة.
- تغييرات غير جافقة (إضافة حقل اختياري، نقطة نهاية جديدة): تُضاف داخل `v1`.
- إلغاء نسخة (Deprecation): ترويسة `Deprecation` + إشعار للمستهلكين قبل الإيقاف — مدة الإلغال **قرار مفتوح Q-API-04**.
- نقطة فحص الصحة (Health) تقع خارج الإصدار: `GET /actuator/health` (انظر [DEPLOYMENT_GUIDE.md](./DEPLOYMENT_GUIDE.md)).

## 4. غلاف الرد القياسي (Standard Response Envelope)

### 4.1 رد ناجح (Success)

| الحقل (Field) | النوع | الوصف |
|---|---|---|
| `success` | boolean | `true` دائمًا في الرد الناجح |
| `data` | object/array | الحمولة الفعلية (Payload) — كائن واحد أو قائمة |
| `meta` | object | بيانات إضافية (Pagination عند القوائم — انظر §5) |
| `correlationId` | string | معرّف الارتباط (Correlation ID) لهذا الطلب (انظر §7) |
| `timestamp` | string | وقت الرد بصيغة ISO 8601 |

### 4.2 رد خاطئ (Error)

| الحقل (Field) | النوع | الوصف |
|---|---|---|
| `success` | boolean | `false` دائمًا |
| `error.code` | string | رمز الخطأ من كتالوج الأخطاء (§8) — ثابت وقابل للبرمجة |
| `error.message` | string | رسالة مفهومة للمستخدم (قابلة للترجمة لاحقًا) |
| `error.details` | array | تفاصيل الحقول المخالفة `{ field, message }` (عند أخطاء التحقق Validation فقط) |
| `correlationId` | string | للربط مع السجلات (Logs) عند الدعم الفني |
| `timestamp` | string | وقت الرد |

قاعدة: لا تُرجَع أبدًا رسائل استثناءات داخلية (Stack Traces) أو تفاصيل قاعدة البيانات في `error.message`.

## 5. التصفح (Pagination) والفرز والبحث

| معامل الاستعلام | الافتراضي | الحد الأقصى | الوصف |
|---|---|---|---|
| `page` | 0 أو 1 (**قرار مفتوح Q-API-05**) | — | رقم الصفحة |
| `size` | 20 | 100 | عدد العناصر في الصفحة |
| `sort` | حسب المورد | — | مثال: `createdAt,desc` |

- حقول `meta` للقوائم: `page`، `size`، `totalElements`، `totalPages`.
- التصفح بالمؤشر (Cursor Pagination) للقوائم الكبيرة/اللحظية (Feed): **قرار مفتوح Q-API-06**.
- فلاتر (Filters) شائعة: `status`، `categoryId`، `sellerId`، نطاق السعر، نطاق التاريخ — تُعرَّف لكل نقطة نهاية في §9.

## 6. التكرارية ومنع التكرار (Idempotency)

- الترويسة: **`Idempotency-Key`** (قيمة فريدة يولّدها العميل، مثل UUID).
- **إلزامية** في تعديلات الطلب/الدفع/التسوية (Mutations) الحرجة: إنشاء طلب (Checkout)، رفع إيصال دفع، التحقق من دفع، طلب تسوية، اعتماد تسوية/صرفها.
- السلوك: إعادة نفس الطلب بنفس المفتاح ونفس الجسم تُرجع الرد الأصلي دون تنفيذ ثانٍ؛ نفس المفتاح بجسم مختلف يُرجع `IDEMPOTENCY_KEY_CONFLICT`.
- مدة احتفاظ المفاتيح (Retention) وطريقة التخزين (Redis مقابل قاعدة البيانات): **قرار مفتوح Q-API-07**.
- عمليات GET آمنة (Safe) وقابلة لإعادة المحاولة طبيعيًا؛ عمليات PATCH يجب أن تكون قابلة للتكرار بأمان (Idempotent by design) حيث أمكن.

## 7. معرّف الارتباط (Correlation ID)

- الترويسة: **`X-Correlation-Id`** — يقبلها الخادم إن أرسلها العميل وإلا يولّدها.
- تُرجَع في كل رد (نجاحًا وخطأً) وداخل الغلاف (§4)، وتُمرَّر من الواجهة الأمامية ← Nginx ← الخلفية ← العامل الخلفي (Worker) ← الخدمات، وتظهر في كل سطر سجل (Log Line).
- تُستخدم لربط شكوى المستخدم بسجلات الخادم وحدث التدقيق (Audit Event).

## 8. كتالوج أكواد الأخطاء (Error Code Catalog)

| رمز الخطأ (Code) | HTTP | المعنى |
|---|---|---|
| **AUTH_UNAUTHENTICATED** | 401 | غير مسجّل / رمز مفقود أو غير صالح |
| **AUTH_INVALID_CREDENTIALS** | 401 | بيانات الدخول غير صحيحة |
| **AUTH_TOKEN_EXPIRED** | 401 | انتهت صلاحية الرمز |
| **AUTH_ACCOUNT_DISABLED** | 403 | الحساب موقوف مؤقتًا/معطّل |
| **AUTH_PASSWORD_POLICY_VIOLATION** | 400 | كلمة المرور لا تستوفي السياسة |
| **VALIDATION_FAILED** | 400 | فشل التحقق العام من المدخلات |
| **VALIDATION_FIELD_REQUIRED** | 400 | حقل إلزامي مفقود |
| **VALIDATION_INVALID_FORMAT** | 400 | صيغة حقل غير صالحة |
| **IDEMPOTENCY_KEY_REQUIRED** | 400 | مفتاح التكرارية غائب في عملية حرجة |
| **IDEMPOTENCY_KEY_CONFLICT** | 409 | المفتاح مستخدم سابقًا بجسم مختلف |
| **NOT_FOUND_RESOURCE** | 404 | المورد غير موجود |
| **NOT_FOUND_USER** | 404 | المستخدم غير موجود |
| **NOT_FOUND_PRODUCT** | 404 | المنتج غير موجود |
| **NOT_FOUND_ORDER** | 404 | الطلب غير موجود |
| **NOT_FOUND_SELLER_ORDER** | 404 | طلب البائع الفرعي غير موجود |
| **FORBIDDEN_ROLE_NOT_ALLOWED** | 403 | الدور (Role) لا يسمح بهذه العملية |
| **FORBIDDEN_NOT_OWNER** | 403 | المورد ليس ملكًا لصاحب الطلب (انظر عزل البائع في [ROLE_PERMISSION_MATRIX.md](./ROLE_PERMISSION_MATRIX.md)) |
| **FORBIDDEN_SELLER_NOT_VERIFIED** | 403 | البائع غير موثّق بعد |
| **INVENTORY_INSUFFICIENT_STOCK** | 409 | الكمية المطلوبة أكبر من المخزون المتاح |
| **INVENTORY_RESERVATION_EXPIRED** | 409 | انتهت صلاحية حجز المخزون |
| **INVENTORY_ITEM_NOT_AVAILABLE** | 409 | المنتج غير متاح للبيع حاليًا |
| **PAYMENT_RECEIPT_REQUIRED** | 409 | يلزم رفع إيصال دفع قبل التحقق |
| **PAYMENT_ALREADY_VERIFIED** | 409 | الدفع موثّق سابقًا — لا إعادة تحقق |
| **PAYMENT_VERIFICATION_CONFLICT** | 409 | تعارض في حالة التحقق (قرار متزامن) |
| **PAYMENT_AMOUNT_MISMATCH** | 422 | مبلغ الإيصال لا يطابق مبلغ الطلب |
| **ORDER_INVALID_STATE_TRANSITION** | 409 | انتقال حالة الطلب غير مسموح |
| **ORDER_ALREADY_CANCELLED** | 409 | الطلب ملغيّ مسبقًا |
| **ORDER_PARENT_NOT_FOUND** | 404 | الطلب الأب (Parent Order) غير موجود |
| **ORDER_SELLER_ALREADY_CONFIRMED** | 409 | أكّد البائع طلبه الفرعي مسبقًا |
| **RATE_LIMIT_EXCEEDED** | 429 | تجاوز حد الطلبات |
| **RATE_LIMIT_LOGIN_THROTTLED** | 429 | محاولات دخول مفرطة — تباطؤ قسري |

ترويسات الحدّ (Rate Limit): `X-RateLimit-Limit` و`X-RateLimit-Remaining` و`Retry-After` — إلزاميتها وحدودها الدقيقة **قرار مفتوح Q-API-08**.

## 9. كتالوج نقاط النهاية (Endpoint Catalog)

الأدوار (Roles): `GUEST` زائر غير مسجّل، `BUYER` مشترٍ فردي، `BUSINESS_BUYER` مشترٍ تجاري، `SELLER` بائع، `OPERATIONS_ADMIN` مدير عمليات، `FINANCIAL_ADMIN` مدير مالي، `PLATFORM_ADMIN` مدير منصة. التفصيل في [ROLE_PERMISSION_MATRIX.md](./ROLE_PERMISSION_MATRIX.md).

### 9.1 الهوية والمصادقة (Identity / Auth)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/auth/register` | GUEST | تسجيل حساب جديد (بريد/جوال + كلمة مرور + دور أولي BUYER) ← بيانات الحساب + رمز | لا (يُفضَّل Idempotency-Key) | `USER_REGISTERED` |
| `POST /api/v1/auth/login` | GUEST | بيانات دخول ← رمز وصول + دور المستخدم | لا | `USER_LOGIN_SUCCEEDED` / `USER_LOGIN_FAILED` |
| `POST /api/v1/auth/logout` | مسجّل | إبطال الرمز الحالي ← نجاح فارغ | نعم | `USER_LOGOUT` |
| `POST /api/v1/auth/refresh` | مسجّل (رمز تجديد) | رمز تجديد صالح ← رمز وصول جديد | لا | — |
| `GET /api/v1/auth/me` | مسجّل | ← ملف المستخدم الحالي + الدور | نعم (GET) | — |
| `POST /api/v1/auth/password-reset/request` | GUEST | بريد/جوال ← قبول (دون كشف وجود الحساب) | نعم | `PASSWORD_RESET_REQUESTED` |
| `POST /api/v1/auth/password-reset/confirm` | GUEST (برمز إعادة تعيين) | رمز + كلمة مرور جديدة ← نجاح | لا | `PASSWORD_RESET_COMPLETED` |
| `PATCH /api/v1/auth/me` | مسجّل | تحديث بيانات الملف الشخصي ← الملف المحدَّث | نعم | `USER_PROFILE_UPDATED` |

### 9.2 البائعون (Sellers) — التقديم والتحقق

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/sellers` (طلب الانضمام) | BUYER / BUSINESS_BUYER | بيانات نشاط البائع ← طلب بائع بحالة `PENDING` | يُفضَّل المفتاح | `SELLER_APPLICATION_SUBMITTED` |
| `GET /api/v1/sellers/me` | SELLER | ← ملف بائع المستخدم الحالي + حالة التحقق | نعم | — |
| `PATCH /api/v1/sellers/me` | SELLER | تحديث بيانات البائع الذاتية ← الملف المحدَّث | نعم | `SELLER_PROFILE_UPDATED` |
| `GET /api/v1/sellers/{sellerId}` | عام GUEST+ | ← الملف العام للبائع الموثّق (الاسم التجاري، التقييم) | نعم | — |
| `POST /api/v1/admin/sellers/{sellerId}/verify` | OPERATIONS_ADMIN | توثيق بائع ← الحالة `VERIFIED` | نعم (**Idempotency-Key إلزامي**) | `SELLER_VERIFIED` |
| `POST /api/v1/admin/sellers/{sellerId}/suspend` | OPERATIONS_ADMIN, PLATFORM_ADMIN | إيقاف بائع مؤقتًا ← الحالة `SUSPENDED` | نعم (**إلزامي المفتاح**) | `SELLER_SUSPENDED` |
| `GET /api/v1/admin/sellers` | OPERATIONS_ADMIN, PLATFORM_ADMIN | قائمة طلبات البائعين (فلتر `status`) | نعم | — |

### 9.3 المزارع (Farms)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/farms` | SELLER (موثّق) | مزرعة جديدة (الاسم، الموقع PostGIS، المساحة) ← المزرعة | يُفضَّل المفتاح | `FARM_CREATED` |
| `GET /api/v1/farms` | SELLER | ← مزارع البائع الحالي فقط (قائمة مرقّمة) | نعم | — |
| `GET /api/v1/farms/{farmId}` | SELLER (المالك) / OPERATIONS_ADMIN | ← تفاصيل المزرعة | نعم | — |
| `PATCH /api/v1/farms/{farmId}` | SELLER (المالك) | تحديث المزرعة ← المحدَّثة | نعم | `FARM_UPDATED` |
| `POST /api/v1/farms/{farmId}/archive` | SELLER (المالك) | أرشفة المزرعة (لا حذف فعلي) ← الحالة | نعم | `FARM_ARCHIVED` |

### 9.4 المتاجر (Stores)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/stores` | SELLER (موثّق) | متجر جديد (الاسم، الوصف، الشعار) ← المتجر | يُفضَّل المفتاح | `STORE_CREATED` |
| `GET /api/v1/stores/{storeSlug}` | عام GUEST+ | ← الصفحة العامة للمتجر + منتجاته | نعم | — |
| `GET /api/v1/sellers/me/stores` | SELLER | ← متاجر البائع الحالي | نعم | — |
| `PATCH /api/v1/stores/{storeId}` | SELLER (مالك المتجر) | تحديث بيانات المتجر ← المحدَّث | نعم | `STORE_UPDATED` |
| `POST /api/v1/stores/{storeId}/archive` | SELLER (المالك) | أرشفة المتجر ← الحالة | نعم | `STORE_ARCHIVED` |

### 9.5 الكتالوج والمنتجات (Catalog / Products)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/categories` | عام GUEST+ | ← شجرة/قائمة التصنيفات | نعم | — |
| `POST /api/v1/admin/categories` | OPERATIONS_ADMIN, PLATFORM_ADMIN | تصنيف جديد ← التصنيف | يُفضَّل المفتاح | `CATEGORY_CREATED` |
| `PATCH /api/v1/admin/categories/{id}` | OPERATIONS_ADMIN, PLATFORM_ADMIN | تحديث تصنيف ← المحدَّث | نعم | `CATEGORY_UPDATED` |
| `POST /api/v1/products` | SELLER (موثّق) | منتج جديد (الاسم، الوصف، السعر، الصور، التصنيف، المتجر/المزرعة) ← المنتج بحالة `DRAFT`/`PENDING_REVIEW` | يُفضَّل المفتاح | `PRODUCT_CREATED` |
| `GET /api/v1/products` | عام GUEST+ | قائمة منتجات منشورة (فلاتر التصنيف/البائع/السعر + ترقيم) | نعم | — |
| `GET /api/v1/products/{productId}` | عام GUEST+ | ← تفاصيل المنتج المنشور + المخزون المتاح | نعم | — |
| `GET /api/v1/sellers/me/products` | SELLER (المالك) | ← منتجات البائع الحالي بجميع الحالات | نعم | — |
| `PATCH /api/v1/products/{productId}` | SELLER (المالك) | تحديث منتج ← المحدَّث | نعم | `PRODUCT_UPDATED` |
| `POST /api/v1/products/{productId}/archive` | SELLER (المالك) | أرشفة المنتج (إيقاف البيع) ← الحالة | نعم | `PRODUCT_ARCHIVED` |
| `POST /api/v1/admin/products/{productId}/approve` | OPERATIONS_ADMIN | اعتماد منتج للنشر ← الحالة `PUBLISHED` | نعم (**المفتاح إلزامي**) | `PRODUCT_APPROVED` |
| `POST /api/v1/admin/products/{productId}/reject` | OPERATIONS_ADMIN | رفض منتج مع سبب ← الحالة مرفوض | نعم (**المفتاح إلزامي**) | `PRODUCT_REJECTED` |
| `POST /api/v1/admin/products/{productId}/hide` | OPERATIONS_ADMIN, PLATFORM_ADMIN | إخفاء منتج منشور ← الحالة مخفي | نعم (**المفتاح إلزامي**) | `PRODUCT_HIDDEN` |

ملاحظة: هيكل المنتج (هل توجد متغيرات/Variants وأحجام في MVP أم منتج واحد بسعر واحد): **قرار مفتوح Q-API-09**.

### 9.6 البحث (Search)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/search/products` | عام GUEST+ | `q` نص حر + فلاتر (تصنيف، سعر، موقع) ← نتائج مرقّمة مرتبة بالصلة | نعم | — |
| `GET /api/v1/search/products?nearby=true&lat=&lng=&radiusKm=` | عام GUEST+ | بحث جغرافي PostGIS بمركز ونصف قطر ← منتجات/متاجر قريبة | نعم | — |
| `GET /api/v1/search/sellers` | عام GUEST+ | `q` ← بائعون/متاجر موثّقون مطابقون | نعم | — |
| `GET /api/v1/search/suggestions` | عام GUEST+ | `q` ← اقتراحات إكمال تلقائي (Autocomplete) | نعم | — |

محرك البحث (قاعدة البيانات مقابل محرك مخصص مثل OpenSearch): **قرار مفتوح Q-API-10**.

### 9.7 سلة التسوق (Cart)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/cart` | BUYER, BUSINESS_BUYER, SELLER (كمانع شراء) | ← سلة المستخدم الحالي مجمّعة حسب البائع | نعم | — |
| `POST /api/v1/cart/items` | مسجّل | إضافة منتج وكمية ← السلة المحدَّثة | يُفضَّل المفتاح | — |
| `PATCH /api/v1/cart/items/{itemId}` | مسجّل (المالك) | تعديل الكمية ← السلة المحدَّثة | نعم | — |
| `DELETE /api/v1/cart/items/{itemId}` | مسجّل (المالك) | حذف عنصر ← السلة المحدَّثة | نعم | — |
| `DELETE /api/v1/cart` | مسجّل | تفريغ السلة بالكامل | نعم | — |

سلة الزائر غير المسجّل (Guest Cart) ودمجها عند تسجيل الدخول (Merge): **قرار مفتوح Q-API-11**.

### 9.8 الطلبات (Orders) — طلب أب + طلبات بائعين فرعية

النموذج المعتمد: **Parent Order (طلب أب)** يُنشأ عند إتمام الشراء (Checkout) ويجمع كل شيء، وينقسم داخليًا إلى **Seller Orders (طلبات بائعين فرعية)** — طلب فرعي واحد لكل بائع مشمول في السلة، ويتتبّع كل بائع طلبه الفرعي فقط.

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/orders` (Checkout) | BUYER, BUSINESS_BUYER | عنوان التسليم + ملاحظات ← **طلب أب** + طلباته الفرعية + المجاميع (بدون دفع إلكتروني) | **نعم — Idempotency-Key إلزامي** | `PARENT_ORDER_CREATED`, `SELLER_ORDER_CREATED` (×N) |
| `GET /api/v1/orders` | BUYER, BUSINESS_BUYER | ← طلبات المشتري الأبوية (قائمة مرقّمة، فلتر `status`) | نعم | — |
| `GET /api/v1/orders/{parentOrderId}` | المشتري (المالك) / OPERATIONS_ADMIN / FINANCIAL_ADMIN | ← الطلب الأب + طلباته الفرعية وحالاتها | نعم | — |
| `POST /api/v1/orders/{parentOrderId}/cancel` | المشتري (المالك) | إلغاء قبل تأكيد البائعين وبشروط الحالة ← الحالة `CANCELLED` | **المفتاح إلزامي** | `PARENT_ORDER_CANCELLED` |
| `GET /api/v1/seller-orders` | SELLER | ← طلبات البائع الفرعية **له فقط** (قائمة مرقّمة) | نعم | — |
| `GET /api/v1/seller-orders/{sellerOrderId}` | SELLER (المالك) / المشتري عبر الطلب الأب / OPERATIONS_ADMIN | ← تفاصيل الطلب الفرعي | نعم | — |
| `POST /api/v1/seller-orders/{sellerOrderId}/confirm` | SELLER (المالك) | تأكيد استلام/قبول الطلب الفرعي ← الحالة `CONFIRMED` | **المفتاح إلزامي** | `SELLER_ORDER_CONFIRMED` |
| `POST /api/v1/seller-orders/{sellerOrderId}/reject` | SELLER (المالك) | رفض الطلب الفرعي مع سبب ← الحالة `REJECTED` | **المفتاح إلزامي** | `SELLER_ORDER_REJECTED` |
| `GET /api/v1/admin/orders` | OPERATIONS_ADMIN, PLATFORM_ADMIN | ← كل الطلبات (للمتابعة) بفلاتر الحالة/التاريخ | نعم | — |

قاعدة المخزون: عند إنشاء الطلب تُحجز الكميات (Reservation)؛ وعند الإلغاء/الرفض تُحرَّر. مدة الحجز الافتراضية: **قرار مفتوح Q-API-12**. رسوم الشحن (Shipping Fees) تُحسب داخل الطلب — آلية الحساب **قرار مفتوح Q-API-13**.

### 9.9 المخزون (Inventory)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/products/{productId}/inventory` | عام (المتاح) / SELLER (التفاصيل الكاملة للمالك) | ← الكمية المتاحة (+ المحجوزة للمالك) | نعم | — |
| `GET /api/v1/sellers/me/inventory` | SELLER | ← مخزون منتجات البائع الحالي | نعم | — |
| `POST /api/v1/inventory/adjustments` | SELLER (مالك المنتج) | تعديل كمية يدوي (+/-) مع سبب ← الكمية الجديدة | **المفتاح إلزامي** | `INVENTORY_ADJUSTED` |
| `GET /api/v1/products/{productId}/inventory/movements` | SELLER (المالك) / OPERATIONS_ADMIN | ← سجل حركات المخزون (للقراءة فقط في MVP) | نعم | — |

لا توجد نقطة نهاية (Endpoint) لحجز/تحرير المخزون من العميل — الحجز داخلي عند إنشاء الطلب فقط.

### 9.10 المدفوعات اليدوية (Payments) — رفع إيصال + تحقق يدوي

> قواعد حاكمة (Canonical): **رفع الإيصال (Upload Receipt) لا يساوي التأكيد (Confirmation)**. لا بوابات دفع (Stripe/PayPal) ولا بيانات بطاقات ولا ضمان وسيط (Escrow). الإجراء المالي الفعلي هو **التحقق اليدوي (Manual Verification)** من الإيصال بواسطة المدير المالي (Financial Admin).

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/orders/{parentOrderId}/payment-receipts` | المشتري (المالك) | رفع صورة/ملف إيصال التحويل (Multipart) + المبلغ المعلن ← إيصال بحالة `PENDING_VERIFICATION` | **المفتاح إلزامي** | `PAYMENT_RECEIPT_UPLOADED` |
| `GET /api/v1/orders/{parentOrderId}/payment-receipts` | المشتري (المالك) / FINANCIAL_ADMIN | ← إيصالات الطلب (بيانات وصفية، وللمالي المحتوى) | نعم | — |
| `GET /api/v1/admin/payment-receipts?status=` | FINANCIAL_ADMIN | ← قائمة الإيصالات المعلّقة للتحقق | نعم | — |
| `POST /api/v1/admin/payment-receipts/{receiptId}/verify` | FINANCIAL_ADMIN | تأكيد مطابقة الإيصال ← حالة الدفع `VERIFIED` + أثر محاسبي (Ledger) | **المفتاح إلزامي** | `PAYMENT_VERIFIED` |
| `POST /api/v1/admin/payment-receipts/{receiptId}/reject` | FINANCIAL_ADMIN | رفض مع سبب ← حالة `REJECTED` وإشعار المشتري | **المفتاح إلزامي** | `PAYMENT_REJECTED` |
| `GET /api/v1/orders/{parentOrderId}/payment-status` | المشتري (المالك) / FINANCIAL_ADMIN / OPERATIONS_ADMIN | ← حالة الدفع الحالية للطلب الأب | نعم | — |

قيود ملف الإيصال (الحجم، الأنواع المسموحة، التخزين في MinIO): **قرار مفتوح Q-API-14**.

### 9.11 دفتر الأستاذ (Ledger) — قراءة إدارية فقط

> **Ledger Immutable (غير قابل للتعديل):** لا توجد أي نقطة نهاية لإنشاء/تعديل/حذف قيود دفتر الأستاذ (No POST/PATCH/DELETE) — القيود تُنشأ داخليًا فقط كأثر (Side Effect) لعمليات الدفع والتسوية، وأي تصحيح يتم بقيد عكسي جديد (Reversing Entry) داخليًا، لا بتعديل القيد الأصلي.

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/admin/ledger-entries` | FINANCIAL_ADMIN, PLATFORM_ADMIN | قائمة قيود (فلاتر: حساب، نوع، تاريخ، طلب) ← قيود مرقّمة | نعم | — (القراءة لا تُدقَّق عادة) |
| `GET /api/v1/admin/ledger-entries/{entryId}` | FINANCIAL_ADMIN, PLATFORM_ADMIN | ← تفاصيل القيد (المبلغ، الأطراف، المصدر، الرابط) | نعم | — |
| `GET /api/v1/admin/ledger/accounts/{accountRef}/balance` | FINANCIAL_ADMIN, PLATFORM_ADMIN | ← رصيد حساب (بائع/منصة) الحالي | نعم | — |

### 9.12 العمولات (Commissions)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/admin/commission-rules` | FINANCIAL_ADMIN, PLATFORM_ADMIN | ← قواعد العمولة السارية (نسبة/فئة) | نعم | — |
| `POST /api/v1/admin/commission-rules` | FINANCIAL_ADMIN / PLATFORM_ADMIN (**قرار مفتوح Q-API-15**: من يملك الإنشاء) | قاعدة جديدة (النسبة، النطاق، تاريخ السريان) ← القاعدة | **المفتاح إلزامي** | `COMMISSION_RULE_CREATED` |
| `POST /api/v1/admin/commission-rules/{ruleId}/deactivate` | FINANCIAL_ADMIN, PLATFORM_ADMIN | إيقاف قاعدة ← الحالة | **المفتاح إلزامي** | `COMMISSION_RULE_DEACTIVATED` |
| `GET /api/v1/admin/commissions/calculations` | FINANCIAL_ADMIN, PLATFORM_ADMIN | ← حسابات عمولة محسوبة على طلبات موثّقة الدفع | نعم | — |

### 9.13 التسويات (Settlements)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/settlements` | SELLER | طلب صرف مستحقاته المستحقة ← طلب تسوية `REQUESTED` | **المفتاح إلزامي** | `SETTLEMENT_REQUESTED` |
| `GET /api/v1/settlements` | SELLER | ← تسويات البائع الحالي فقط | نعم | — |
| `GET /api/v1/settlements/{settlementId}` | SELLER (المالك) / FINANCIAL_ADMIN | ← تفاصيل التسوية | نعم | — |
| `GET /api/v1/admin/settlements?status=` | FINANCIAL_ADMIN, PLATFORM_ADMIN | ← قائمة التسويات المعلّقة | نعم | — |
| `POST /api/v1/admin/settlements/{settlementId}/approve` | FINANCIAL_ADMIN | اعتماد التسوية ← الحالة `APPROVED` | **المفتاح إلزامي** | `SETTLEMENT_APPROVED` |
| `POST /api/v1/admin/settlements/{settlementId}/mark-paid` | FINANCIAL_ADMIN | تأكيد الصرف الفعلي ← الحالة `PAID` + قيد دفتر أستاذ | **المفتاح إلزامي** | `SETTLEMENT_PAID` |
| `POST /api/v1/admin/settlements/{settlementId}/reject` | FINANCIAL_ADMIN | رفض مع سبب ← الحالة `REJECTED` | **المفتاح إلزامي** | `SETTLEMENT_REJECTED` |

### 9.14 اللوجستيات (Logistics)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/seller-orders/{sellerOrderId}/shipments` | SELLER (مالك الطلب الفرعي) | إنشاء شحنة (الناقل، رقم التتبع، ملاحظات) ← الشحنة | **المفتاح إلزامي** | `SHIPMENT_CREATED` |
| `PATCH /api/v1/shipments/{shipmentId}/status` | SELLER (المالك) / OPERATIONS_ADMIN | تحديث حالة الشحنة ← المحدَّثة | نعم | `SHIPMENT_STATUS_UPDATED` |
| `GET /api/v1/shipments/{shipmentId}` | المشتري عبر الطلب الأب / SELLER (المالك) / OPERATIONS_ADMIN | ← تفاصيل الشحنة والتتبع | نعم | — |
| `GET /api/v1/orders/{parentOrderId}/tracking` | المشتري (المالك) / OPERATIONS_ADMIN | ← تتبع مجمّع لكل الطلبات الفرعية | نعم | — |

نطاق MVP: تتبع يدوي بحالات (بدون تكامل شركات شحن خارجية) — قرار التكامل المستقبلي **قرار مفتوح Q-API-16**. تأكيد الاستلام (Delivery Confirmation) من المشتري نقطة نهاية محتملة — **قرار مفتوح Q-API-17**.

### 9.15 الإشعارات (Notifications)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/notifications` | مسجّل | ← إشعارات المستخدم الحالي (الأحدث أولًا، مرقّمة) | نعم | — |
| `PATCH /api/v1/notifications/{notificationId}/read` | مسجّل (المالك) | تعليم كمقروء ← الحالة | نعم | — |
| `POST /api/v1/notifications/read-all` | مسجّل | تعليم الكل كمقروء ← العدد | نعم | — |

قنوات الإشعار في MVP (داخل التطبيق فقط أم بريد/رسائل SMS أيضًا): **قرار مفتوح Q-API-18**.

### 9.16 التقييمات (Reviews)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `POST /api/v1/reviews` | BUYER, BUSINESS_BUYER | تقييم منتج/بائع بعد شراء موثّق (نجوم + تعليق) ← التقييم | يُفضَّل المفتاح | `REVIEW_CREATED` |
| `GET /api/v1/products/{productId}/reviews` | عام GUEST+ | ← تقييمات المنتج المنشورة | نعم | — |
| `PATCH /api/v1/reviews/{reviewId}` | كاتب التقييم (المالك) | تعديل التقييم ← المحدَّث | نعم | `REVIEW_UPDATED` |
| `DELETE /api/v1/reviews/{reviewId}` | كاتب التقييم / OPERATIONS_ADMIN | حذف/سحب التقييم | نعم | `REVIEW_DELETED` |
| `POST /api/v1/admin/reviews/{reviewId}/hide` | OPERATIONS_ADMIN | إخفاء تقييم مخالف ← الحالة مخفي | نعم (**المفتاح إلزامي**) | `REVIEW_HIDDEN` |

شرط الأهلية للتقييم (شراء موثّق الدفع/مستلم) وقيود التكرار: **قرار مفتوح Q-API-19**.

### 9.17 الإدارة (Admin) — المستخدمون والأدوار

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/admin/users` | PLATFORM_ADMIN | قائمة مستخدمين (فلتر دور/حالة/بحث) | نعم | — |
| `PATCH /api/v1/admin/users/{userId}/status` | PLATFORM_ADMIN | تفعيل/تعطيل حساب ← الحالة | **المفتاح إلزامي** | `USER_STATUS_CHANGED` |
| `PATCH /api/v1/admin/users/{userId}/roles` | PLATFORM_ADMIN | تعيين/سحب أدوار ← الأدوار الجديدة | **المفتاح إلزامي** | `USER_ROLES_CHANGED` |
| `GET /api/v1/admin/dashboard/summary` | OPERATIONS_ADMIN, PLATFORM_ADMIN | ← مؤشرات تشغيلية (طلبات اليوم، بائعون معلّقون، منتجات بانتظار الاعتماد) | نعم | — |
| `GET /api/v1/admin/dashboard/financial-summary` | FINANCIAL_ADMIN, PLATFORM_ADMIN | ← مؤشرات مالية (مدفوعات معلّقة، تسويات مستحقة) | نعم | — |

### 9.18 التدقيق (Audit)

| Method & Path | Roles | Request / Response Summary | Idempotent? | Audit Event |
|---|---|---|---|---|
| `GET /api/v1/admin/audit-logs` | PLATFORM_ADMIN (+ نطاق مقيّد للعمليات/المالية — انظر المصفوفة) | قائمة أحداث تدقيق (فلاتر: فاعل، فعل، كيان، تاريخ) | نعم | — |
| `GET /api/v1/admin/audit-logs/{auditId}` | PLATFORM_ADMIN | ← تفاصيل الحدث (الفاعل، الهدف، قبل/بعد، `correlationId`) | نعم | — |

لا توجد أي نقطة نهاية لكتابة سجلات التدقيق من العميل — تُنشأ جميعها داخليًا (Internal) عند وقوع الأحداث المصرَّح بها في الأعمدة أعلاه.

## 10. جدول ملخص الصلاحيات حسب الوحدة (Permissions Summary)

| الوحدة (Module) | GUEST | BUYER / BUSINESS_BUYER | SELLER | OPERATIONS_ADMIN | FINANCIAL_ADMIN | PLATFORM_ADMIN |
|---|---|---|---|---|---|---|
| Identity | تسجيل/دخول | ملفه فقط | ملفه فقط | — | — | إدارة المستخدمين/الأدوار |
| Sellers | عرض عام موثّق | تقديم طلب انضمام | ملفه | توثيق/إيقاف | — | توثيق/إيقاف |
| Farms / Stores | عرض عام | — | ملكه فقط | قراءة إشرافية | — | قراءة |
| Catalog | تصفح منشور | تصفح منشور | منتجاته + إنشاء | اعتماد/إخفاء | — | اعتماد/إخفاء |
| Search | ✔ | ✔ | ✔ | ✔ | ✔ | ✔ |
| Cart | — | سلّته | (كمشترٍ) سلّته | — | — | — |
| Orders | — | طلباته الأبوية | طلباته الفرعية فقط | كل الطلبات (إشراف) | حالة الدفع فقط | إشراف |
| Inventory | المتاح فقط | المتاح فقط | مخزونه + تعديل | قراءة | — | قراءة |
| Payments | — | رفع إيصال لطلبه | — | حالة فقط (لا تحقق) | تحقق/رفض (✔) | مقيّد بشروط (انظر §11) |
| Ledger | ❌ | ❌ | ❌ (عبر تسوياته فقط) | ❌ | قراءة ✔ | قراءة ✔ |
| Commissions | ❌ | ❌ | ❌ | ❌ | إدارة ✔ | إدارة ✔ |
| Settlements | ❌ | ❌ | طلب/عرض ملكه | ❌ | اعتماد/صرف ✔ | اعتماد مقيّد |
| Logistics | ❌ | تتبع طلبه | شحن طلباته الفرعية | إشراف | ❌ | إشراف |
| Notifications | ❌ | الخاصة به | الخاصة به | الخاصة به | الخاصة به | الخاصة به |
| Reviews | قراءة | كتابة بشروط شراء | قراءة عن منتجاته | إخفاء مخالفة | ❌ | إخفاء |
| Audit | ❌ | ❌ | ❌ | نطاق عملياتي مقيّد | نطاق مالي مقيّد | ✔ كامل |

التفصيل الملزم على مستوى القدرة في [ROLE_PERMISSION_MATRIX.md](./ROLE_PERMISSION_MATRIX.md)، والتحقق على مستوى المورد (Resource-Level) إلزامي في كل نقطة نهاية.

## 11. ملاحظات حوكمة العقود

1. **صلاحية مدير المنصة في العمليات المالية:** هل يجوز لـ PLATFORM_ADMIN التحقق من دفعة أو اعتماد تسوية، أم يُقصر ذلك على FINANCIAL_ADMIN مع صلاحية طارئة (Break-Glass) موثّقة؟ — **قرار مفتوح Q-API-20** (يجب حسمه مع [ROLE_PERMISSION_MATRIX.md](./ROLE_PERMISSION_MATRIX.md)).
2. فصل الواجبات (Separation of Duties): لا يجوز لـ OPERATIONS_ADMIN التحقق من المدفوعات (انظر §9.10)، ولا يجوز التحقق الذاتي (Self-Verification) من أي طرف في معاملته الخاصة دون ضوابط إضافية — التفصيل في مصفوفة الأدوار.
3. **OpenAPI:** تُولَّد مواصفات OpenAPI في Phase 1 من وحدات التحكم (Controllers) داخل كود Spring Boot (وليس يدويًا)، ويُحتفظ بها كمرجع حيّ متزامن مع التنفيذ؛ هذه الوثيقة هي المرجع التصميمي الحاكم عند أي تعارض حتى اعتماد Phase 1.
4. اختبارات العقود (Contract Tests) بين الواجهة الأمامية والخلفية والسلوك المتوقع لكل خطأ في §8: تُعرَّف في Phase 1.
