export const ORDER_STATUS: Record<string, string> = {
  PENDING: "قيد المراجعة",
  ACCEPTED: "مقبول",
  REJECTED: "مرفوض",
  AWAITING_PAYMENT: "بانتظار الدفع",
  PAID: "مدفوع",
  PREPARING: "قيد التجهيز",
  READY_FOR_DELIVERY: "جاهز للتسليم",
  IN_DELIVERY: "في الطريق",
  COMPLETED: "مكتمل",
  CANCELLED: "ملغى",
  REFUNDED: "مسترد",
  DISPUTED: "نزاع",
};

export const PAYMENT_STATUS: Record<string, string> = {
  INITIATED: "بانتظار الإيصال",
  PENDING_VERIFICATION: "قيد مراجعة الإيصال",
  VERIFIED: "معتمد",
  FAILED: "فشل",
  REJECTED: "مرفوض",
  EXPIRED: "منتهي",
  REFUNDED: "مسترد",
  PARTIALLY_REFUNDED: "مسترد جزئياً",
};

export const PRODUCT_STATUS: Record<string, string> = {
  DRAFT: "مسودة",
  UNDER_REVIEW: "قيد المراجعة",
  PUBLISHED: "منشور",
  REJECTED: "مرفوض",
  SUSPENDED: "موقوف",
};

export const SELLER_STATUS: Record<string, string> = {
  REGISTERED: "مسجل",
  PROFILE_COMPLETED: "الملف مكتمل",
  PENDING_VERIFICATION: "بانتظار الاعتماد",
  APPROVED: "معتمد",
  REJECTED: "مرفوض",
  SUSPENDED: "موقوف",
};

export const SETTLEMENT_STATUS: Record<string, string> = {
  REQUESTED: "مطلوب",
  UNDER_REVIEW: "قيد المراجعة",
  APPROVED: "معتمد",
  REJECTED: "مرفوض",
  PROCESSING: "قيد التنفيذ",
  COMPLETED: "مكتمل",
  CANCELLED: "ملغى",
};

export const UNIT_LABELS: Record<string, string> = {
  KG: "كجم",
  TON: "طن",
  PIECE: "قطعة",
  SACK: "جوال",
  BUNDLE: "حزمة",
  LITER: "لتر",
};
