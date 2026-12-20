export interface User {
  id: string;
  fullName: string;
  email: string;
  phone?: string | null;
  role: string;
  accountType: string;
  businessName?: string | null;
  enabled: boolean;
}

export interface AuthResponse {
  accessToken: string;
  tokenType: string;
  expiresAt: string;
  user: User;
}

export interface Category {
  id: string;
  parentId?: string | null;
  nameAr: string;
  nameEn?: string | null;
  slug: string;
  sortOrder: number;
  active: boolean;
}

export interface Product {
  id: string;
  storeId: string;
  storeName?: string | null;
  sellerId: string;
  categoryId: string;
  categoryName?: string | null;
  name: string;
  description?: string | null;
  unit: string;
  priceMinor: number;
  imageUrl?: string | null;
  status: string;
  moderationReason?: string | null;
  availableQty: number;
  totalQty: number;
  reservedQty: number;
  createdAt?: string;
}

export interface Page<T> {
  content: T[];
  page: number;
  size: number;
  totalElements: number;
  totalPages: number;
}

export interface CartItem {
  id: string;
  productId: string;
  name: string;
  unit: string;
  unitPriceMinor: number;
  quantity: number;
  lineTotalMinor: number;
}

export interface Cart {
  items: CartItem[];
  totalMinor: number;
  itemCount: number;
}

export interface OrderItem {
  id: string;
  productId: string;
  productName: string;
  unit: string;
  unitPriceMinor: number;
  quantity: number;
  lineTotalMinor: number;
}

export interface SellerOrder {
  id: string;
  parentOrderId: string;
  sellerId: string;
  storeId: string;
  storeName?: string | null;
  status: string;
  subtotalMinor: number;
  commissionMinor: number;
  commissionRateBps: number;
  shippingMinor: number;
  rejectionReason?: string | null;
  disputeReason?: string | null;
  buyerName?: string | null;
  buyerPhone?: string | null;
  deliveryCity?: string | null;
  deliveryAddress?: string | null;
  acceptedAt?: string | null;
  completedAt?: string | null;
  createdAt?: string;
  items: OrderItem[];
}

export interface Payment {
  id: string;
  parentOrderId: string;
  attemptNo: number;
  status: string;
  method?: string | null;
  amountMinor: number;
  externalReference?: string | null;
  receiptUrl?: string | null;
  receiptNotes?: string | null;
  submittedAt?: string | null;
  verifiedAt?: string | null;
  rejectionReason?: string | null;
}

export interface ParentOrder {
  id: string;
  buyerId: string;
  status: string;
  partiallyFulfilled: boolean;
  totalMinor: number;
  commissionTotalMinor: number;
  shippingTotalMinor: number;
  paymentMethod?: string | null;
  buyerName?: string | null;
  buyerPhone?: string | null;
  deliveryCity?: string | null;
  deliveryAddress?: string | null;
  notes?: string | null;
  createdAt?: string;
  completedAt?: string | null;
  sellerOrders: SellerOrder[];
  payments: Payment[];
}

export interface Store {
  id: string;
  sellerId: string;
  name: string;
  slug: string;
  description?: string | null;
  logoUrl?: string | null;
  city?: string | null;
  latitude?: number | null;
  longitude?: number | null;
}

export interface PublicStore {
  store: Store;
  sellerName: string;
}

export interface Farm {
  id: string;
  name: string;
  city?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  sizeNote?: string | null;
  description?: string | null;
}

export interface SellerProfile {
  id: string;
  userId: string;
  businessName: string;
  description?: string | null;
  city?: string | null;
  contactPhone?: string | null;
  status: string;
  documentsNote?: string | null;
  rejectionReason?: string | null;
  createdAt?: string;
}

export interface Earnings {
  sellerPayableMinor: number;
  pendingSettlementMinor: number;
  availableMinor: number;
  grossCompletedMinor: number;
  commissionMinor: number;
  completedOrdersCount: number;
}

export interface Settlement {
  id: string;
  sellerId: string;
  sellerName?: string | null;
  status: string;
  amountMinor: number;
  transferReference?: string | null;
  transferMethod?: string | null;
  notes?: string | null;
  rejectionReason?: string | null;
  reviewedAt?: string | null;
  paidAt?: string | null;
  createdAt?: string;
}

export interface LedgerEntry {
  id: string;
  journalId: string;
  accountCode: string;
  debitMinor: number;
  creditMinor: number;
  referenceType: string;
  referenceId?: string | null;
  description?: string | null;
  createdAt: string;
}

export interface LedgerSummary {
  totalDebits: number;
  totalCredits: number;
  balanced: boolean;
  accounts: { accountCode: string; debitMinor: number; creditMinor: number; balanceMinor: number }[];
}

export interface Notification {
  id: string;
  type: string;
  title: string;
  body?: string | null;
  referenceType?: string | null;
  referenceId?: string | null;
  isRead: boolean;
  createdAt: string;
}

export interface Review {
  id: string;
  productId: string;
  buyerId: string;
  buyerName: string;
  rating: number;
  comment?: string | null;
  createdAt: string;
}

export interface AdminUser {
  id: string;
  fullName: string;
  email: string;
  phone?: string | null;
  role: string;
  accountType: string;
  businessName?: string | null;
  enabled: boolean;
  createdAt: string;
}

export interface AuditLog {
  id: string;
  actorUserId?: string | null;
  action: string;
  entityType?: string | null;
  entityId?: string | null;
  details?: string | null;
  ipAddress?: string | null;
  createdAt: string;
}
