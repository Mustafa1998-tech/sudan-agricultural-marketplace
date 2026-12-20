package com.sudanmarket.commerce.api;

import com.sudanmarket.commerce.domain.OrderStatus;
import com.sudanmarket.commerce.domain.PaymentStatus;
import com.sudanmarket.commerce.domain.SettlementStatus;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

public final class CommerceDtos {

    private CommerceDtos() {
    }

    // ---------- cart
    public record AddCartItemRequest(@NotNull(message = "المنتج مطلوب") UUID productId,
                                     @Min(value = 1, message = "الكمية يجب أن تكون 1 على الأقل") long quantity) {
    }

    public record UpdateCartItemRequest(@Min(value = 1, message = "الكمية يجب أن تكون 1 على الأقل") long quantity) {
    }

    public record CartItemView(UUID id, UUID productId, String name, String unit, long unitPriceMinor,
                               long quantity, long lineTotalMinor) {
    }

    public record CartView(List<CartItemView> items, long totalMinor, int itemCount) {
    }

    // ---------- orders
    public record CheckoutRequest(
            @NotBlank(message = "اسم المشتري مطلوب") String buyerName,
            String buyerPhone,
            @NotBlank(message = "مدينة التسليم مطلوبة") String deliveryCity,
            @NotBlank(message = "عنوان التسليم مطلوب") String deliveryAddress,
            String notes,
            @NotBlank(message = "طريقة الدفع مطلوبة") String paymentMethod) {
    }

    public record OrderItemView(UUID id, UUID productId, String productName, String unit,
                                long unitPriceMinor, long quantity, long lineTotalMinor) {
    }

    public record SellerOrderView(UUID id, UUID parentOrderId, UUID sellerId, UUID storeId, String storeName,
                                  OrderStatus status, long subtotalMinor, long commissionMinor,
                                  int commissionRateBps, long shippingMinor, String rejectionReason,
                                  String disputeReason, String buyerName, String buyerPhone,
                                  String deliveryCity, String deliveryAddress, Instant acceptedAt,
                                  Instant completedAt, Instant createdAt, List<OrderItemView> items) {
    }

    public record PaymentView(UUID id, UUID parentOrderId, int attemptNo, PaymentStatus status, String method,
                              long amountMinor, String externalReference, String receiptUrl,
                              String receiptNotes, Instant submittedAt, Instant verifiedAt,
                              String rejectionReason) {
    }

    public record ParentOrderView(UUID id, UUID buyerId, OrderStatus status, boolean partiallyFulfilled,
                                  long totalMinor, long commissionTotalMinor, long shippingTotalMinor,
                                  String paymentMethod, String buyerName, String buyerPhone,
                                  String deliveryCity, String deliveryAddress, String notes,
                                  Instant createdAt, Instant completedAt,
                                  List<SellerOrderView> sellerOrders, List<PaymentView> payments) {
    }

    public record RejectRequest(@NotBlank(message = "سبب الرفض مطلوب") String reason) {
    }

    public record DisputeRequest(@NotBlank(message = "سبب النزاع مطلوب") String reason) {
    }

    public record PaymentRejectRequest(@NotBlank(message = "سبب الرفض مطلوب") String reason) {
    }

    public record DisputeResolveRequest(@NotBlank(message = "القرار مطلوب") String resolution,
                                        @NotBlank(message = "السبب مطلوب") String reason) {
    }

    // ---------- ledger
    public record LedgerEntryView(UUID id, UUID journalId, String accountCode, long debitMinor, long creditMinor,
                                  String referenceType, UUID referenceId, UUID parentOrderId, UUID sellerId,
                                  String description, Instant createdAt) {
    }

    public record AccountBalance(String accountCode, long debitMinor, long creditMinor, long balanceMinor) {
    }

    public record LedgerSummaryView(long totalDebits, long totalCredits, boolean balanced,
                                    List<AccountBalance> accounts) {
    }

    // ---------- settlements
    public record SettlementView(UUID id, UUID sellerId, String sellerName, SettlementStatus status,
                                 long amountMinor, String transferReference, String transferMethod,
                                 String notes, String rejectionReason, UUID requestedBy, UUID reviewedBy,
                                 Instant reviewedAt, Instant paidAt, Instant createdAt) {
    }

    public record SettlementRequest(String notes) {
    }

    public record SettlementCompleteRequest(@NotBlank(message = "مرجع التحويل مطلوب") String transferReference,
                                            @NotBlank(message = "وسيلة التحويل مطلوبة") String transferMethod) {
    }

    public record EarningsView(long sellerPayableMinor, long pendingSettlementMinor, long availableMinor,
                               long grossCompletedMinor, long commissionMinor, long completedOrdersCount) {
    }

    // ---------- reviews
    public record ReviewRequest(@NotNull UUID productId,
                                @Min(value = 1, message = "التقييم من 1 إلى 5") @Max(value = 5, message = "التقييم من 1 إلى 5") int rating,
                                String comment) {
    }

    public record ReviewView(UUID id, UUID productId, UUID buyerId, String buyerName, int rating,
                             String comment, Instant createdAt) {
    }

    // ---------- notifications
    public record NotificationView(UUID id, String type, String title, String body, String referenceType,
                                   UUID referenceId, boolean isRead, Instant createdAt) {
    }

    // ---------- administration
    public record AdminUserView(UUID id, String fullName, String email, String phone, String role,
                                String accountType, String businessName, boolean enabled, Instant createdAt) {
    }

    public record RoleUpdateRequest(@NotBlank String role) {
    }

    public record EnabledUpdateRequest(@NotNull Boolean enabled) {
    }

    public record SettingsUpdateRequest(@NotNull Map<String, String> values) {
    }

    public record AuditLogView(UUID id, UUID actorUserId, String action, String entityType, UUID entityId,
                               String details, String ipAddress, Instant createdAt) {
    }
}
