package com.sudanmarket.commerce.application;

import com.sudanmarket.catalog.domain.Inventory;
import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.commerce.api.CommerceDtos.ParentOrderView;
import com.sudanmarket.commerce.api.CommerceDtos.SellerOrderView;
import com.sudanmarket.commerce.domain.InventoryReservation;
import com.sudanmarket.commerce.domain.InventoryReservationRepository;
import com.sudanmarket.commerce.domain.OrderStatus;
import com.sudanmarket.commerce.domain.ParentOrder;
import com.sudanmarket.commerce.domain.ParentOrderRepository;
import com.sudanmarket.commerce.domain.Payment;
import com.sudanmarket.commerce.domain.PaymentRepository;
import com.sudanmarket.commerce.domain.PaymentStatus;
import com.sudanmarket.commerce.domain.ReservationStatus;
import com.sudanmarket.commerce.domain.SellerOrder;
import com.sudanmarket.commerce.domain.SellerOrderRepository;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.sellers.domain.SellerStatus;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import com.sudanmarket.shared.outbox.NotificationPayload;
import com.sudanmarket.shared.outbox.OutboxService;
import com.sudanmarket.shared.settings.PlatformSettingsService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class OrderService {

    private final ParentOrderRepository parentOrderRepository;
    private final SellerOrderRepository sellerOrderRepository;
    private final InventoryReservationRepository reservationRepository;
    private final InventoryRepository inventoryRepository;
    private final PaymentRepository paymentRepository;
    private final SellerProfileRepository sellerRepository;
    private final PlatformSettingsService settings;
    private final OutboxService outboxService;
    private final AuditService auditService;
    private final LedgerService ledgerService;
    private final CommerceMapper mapper;

    // ------------------------------------------------------------------ queries

    public PageResponse<ParentOrderView> buyerOrders(UUID buyerId, int page, int size) {
        Page<ParentOrder> orders = parentOrderRepository.findByBuyerIdOrderByCreatedAtDesc(buyerId,
                PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt")));
        return PageResponse.from(orders, o -> mapper.toParentView(o, false));
    }

    public ParentOrderView buyerOrder(UUID buyerId, UUID parentId) {
        ParentOrder parent = requireOwnParent(buyerId, parentId);
        return mapper.toParentView(parent, true);
    }

    public PageResponse<SellerOrderView> sellerOrders(UUID userId, OrderStatus status, int page, int size) {
        SellerProfile profile = requireSeller(userId);
        PageRequest pageable = PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt"));
        Page<SellerOrder> orders = status == null
                ? sellerOrderRepository.findBySellerIdOrderByCreatedAtDesc(profile.getId(), pageable)
                : sellerOrderRepository.findBySellerIdAndStatus(profile.getId(), status, pageable);
        return PageResponse.from(orders, so -> mapper.toSellerOrderView(so, parentOrderRepository.findById(so.getParentOrderId()).orElse(null)));
    }

    public PageResponse<ParentOrderView> adminOrders(int page, int size) {
        Page<ParentOrder> orders = parentOrderRepository.findAllByOrderByCreatedAtDesc(
                PageRequest.of(page, Math.min(size, 50)));
        return PageResponse.from(orders, o -> mapper.toParentView(o, true));
    }

    // ------------------------------------------------------------------ seller transitions

    @Transactional
    public SellerOrderView accept(UUID userId, UUID sellerOrderId) {
        SellerProfile profile = requireApprovedSeller(userId);
        SellerOrder so = requireOwnSellerOrder(profile, sellerOrderId);
        if (so.getStatus() != OrderStatus.PENDING) {
            throw ApiException.conflict("ORDER_INVALID_STATE", "لا يمكن قبول الطلب في حالته الحالية");
        }
        so.setStatus(OrderStatus.ACCEPTED);
        so.setAcceptedAt(Instant.now());
        sellerOrderRepository.save(so);
        tryAdvanceToAwaitingPayment(so.getParentOrderId());
        auditService.record(userId, "SELLER_ORDER_ACCEPTED", "SellerOrder", so.getId(), null);
        notifyBuyer(so, "تم قبول جزء من طلبك", "قبل البائع طلبك، بانتظار الدفع");
        return sellerOrderView(so);
    }

    @Transactional
    public SellerOrderView reject(UUID userId, UUID sellerOrderId, String reason) {
        SellerProfile profile = requireApprovedSeller(userId);
        SellerOrder so = requireOwnSellerOrder(profile, sellerOrderId);
        if (so.getStatus() != OrderStatus.PENDING) {
            throw ApiException.conflict("ORDER_INVALID_STATE", "لا يمكن رفض الطلب في حالته الحالية");
        }
        releaseReservations(so.getId());
        so.setStatus(OrderStatus.REJECTED);
        so.setRejectionReason(reason);
        sellerOrderRepository.save(so);
        recomputeParent(so.getParentOrderId());
        auditService.record(userId, "SELLER_ORDER_REJECTED", "SellerOrder", so.getId(), reason);
        notifyBuyer(so, "تم رفض جزء من طلبك", "رفض البائع الطلب: " + reason);
        return sellerOrderView(so);
    }

    @Transactional
    public SellerOrderView markPreparing(UUID userId, UUID sellerOrderId) {
        SellerProfile profile = requireSeller(userId);
        SellerOrder so = requireOwnSellerOrder(profile, sellerOrderId);
        if (so.getStatus() != OrderStatus.PAID) {
            throw ApiException.conflict("ORDER_INVALID_STATE", "يجب تأكيد الدفع أولاً");
        }
        so.setStatus(OrderStatus.PREPARING);
        sellerOrderRepository.save(so);
        recomputeParent(so.getParentOrderId());
        auditService.record(userId, "ORDER_PREPARING", "SellerOrder", so.getId(), null);
        notifyBuyer(so, "جارٍ تجهيز طلبك", "بدأ البائع تجهيز الشحنة");
        return sellerOrderView(so);
    }

    @Transactional
    public SellerOrderView markReady(UUID userId, UUID sellerOrderId) {
        SellerProfile profile = requireSeller(userId);
        SellerOrder so = requireOwnSellerOrder(profile, sellerOrderId);
        if (so.getStatus() != OrderStatus.PREPARING) {
            throw ApiException.conflict("ORDER_INVALID_STATE", "الطلب ليس قيد التجهيز");
        }
        so.setStatus(OrderStatus.READY_FOR_DELIVERY);
        sellerOrderRepository.save(so);
        recomputeParent(so.getParentOrderId());
        auditService.record(userId, "ORDER_READY", "SellerOrder", so.getId(), null);
        notifyBuyer(so, "طلبك جاهز للتسليم", "يمكن الآن بدء التسليم");
        return sellerOrderView(so);
    }

    @Transactional
    public SellerOrderView markInDelivery(UUID userId, UUID sellerOrderId) {
        SellerProfile profile = requireSeller(userId);
        SellerOrder so = requireOwnSellerOrder(profile, sellerOrderId);
        if (so.getStatus() != OrderStatus.READY_FOR_DELIVERY) {
            throw ApiException.conflict("ORDER_INVALID_STATE", "الطلب ليس جاهزاً للتسليم");
        }
        so.setStatus(OrderStatus.IN_DELIVERY);
        sellerOrderRepository.save(so);
        recomputeParent(so.getParentOrderId());
        auditService.record(userId, "ORDER_IN_DELIVERY", "SellerOrder", so.getId(), null);
        notifyBuyer(so, "طلبك في الطريق", "بدأ تسليم طلبك");
        return sellerOrderView(so);
    }

    // ------------------------------------------------------------------ buyer transitions

    @Transactional
    public SellerOrderView confirmReceipt(UUID buyerId, UUID sellerOrderId) {
        SellerOrder so = sellerOrderRepository.findById(sellerOrderId)
                .orElseThrow(() -> ApiException.notFound("ORDER_NOT_FOUND", "الطلب غير موجود"));
        ParentOrder parent = requireOwnParent(buyerId, so.getParentOrderId());
        if (so.getStatus() != OrderStatus.IN_DELIVERY) {
            throw ApiException.conflict("ORDER_INVALID_STATE", "لا يمكن تأكيد الاستلام قبل التسليم");
        }
        confirmReservations(so.getId());
        so.setStatus(OrderStatus.COMPLETED);
        so.setCompletedAt(Instant.now());
        sellerOrderRepository.save(so);
        recomputeParent(parent.getId());
        auditService.record(buyerId, "ORDER_COMPLETED", "SellerOrder", so.getId(), null);
        notifySeller(so, "اكتمل طلب", "أكد المشتري استلام الطلب");
        return sellerOrderView(so);
    }

    @Transactional
    public SellerOrderView dispute(UUID userId, UUID sellerOrderId, String reason) {
        SellerOrder so = sellerOrderRepository.findById(sellerOrderId)
                .orElseThrow(() -> ApiException.notFound("ORDER_NOT_FOUND", "الطلب غير موجود"));
        ParentOrder parent = parentOrderRepository.findById(so.getParentOrderId())
                .orElseThrow(() -> ApiException.notFound("ORDER_NOT_FOUND", "الطلب غير موجود"));
        SellerProfile profile = sellerRepository.findByUserId(userId).orElse(null);
        boolean isBuyer = parent.getBuyerId().equals(userId);
        boolean isSeller = profile != null && so.getSellerId().equals(profile.getId());
        if (!isBuyer && !isSeller) {
            throw ApiException.notOwner();
        }
        if (so.getStatus() == OrderStatus.COMPLETED) {
            int days = settings.getInt("dispute_window_days", 7);
            if (so.getCompletedAt() == null
                    || so.getCompletedAt().isBefore(Instant.now().minus(days, ChronoUnit.DAYS))) {
                throw ApiException.conflict("DISPUTE_WINDOW_EXPIRED", "انتهت مهلة فتح النزاع");
            }
        } else if (so.getStatus().isTerminal() || so.getStatus() == OrderStatus.DISPUTED) {
            throw ApiException.conflict("ORDER_INVALID_STATE", "لا يمكن فتح نزاع على الطلب في حالته الحالية");
        }
        so.setStatus(OrderStatus.DISPUTED);
        so.setDisputeReason(reason);
        sellerOrderRepository.save(so);
        recomputeParent(parent.getId());
        auditService.record(userId, "ORDER_DISPUTED", "SellerOrder", so.getId(), reason);
        if (isBuyer) {
            notifySeller(so, "نزاع على طلب", "فتح المشتري نزاعاً: " + reason);
        } else {
            notify(parent.getBuyerId(), "نزاع على طلب", "فتح البائع نزاعاً: " + reason,
                    "SELLER_ORDER", so.getId());
        }
        return sellerOrderView(so);
    }

    @Transactional
    public ParentOrderView cancelParent(UUID buyerId, UUID parentId) {
        ParentOrder parent = requireOwnParent(buyerId, parentId);
        List<SellerOrder> orders = sellerOrderRepository.findByParentOrderId(parentId);
        for (SellerOrder so : orders) {
            OrderStatus s = so.getStatus();
            boolean cancellable = s.isTerminal() || s == OrderStatus.PENDING || s == OrderStatus.ACCEPTED
                    || s == OrderStatus.AWAITING_PAYMENT;
            if (!cancellable) {
                throw ApiException.conflict("ORDER_NOT_CANCELLABLE", "لا يمكن الإلغاء بعد تأكيد الدفع أو بدء التجهيز");
            }
        }
        for (SellerOrder so : orders) {
            if (!so.getStatus().isTerminal()) {
                releaseReservations(so.getId());
                so.setStatus(OrderStatus.CANCELLED);
                sellerOrderRepository.save(so);
                notifySeller(so, "إلغاء طلب", "ألغى المشتري طلبه");
            }
        }
        parent.setStatus(OrderStatus.CANCELLED);
        parentOrderRepository.save(parent);
        paymentRepository.findByParentOrderIdOrderByAttemptNoAsc(parentId).stream()
                .filter(p -> p.getStatus() == PaymentStatus.INITIATED || p.getStatus() == PaymentStatus.PENDING_VERIFICATION)
                .forEach(p -> {
                    p.setStatus(PaymentStatus.EXPIRED);
                    paymentRepository.save(p);
                });
        auditService.record(buyerId, "ORDER_CANCELLED", "ParentOrder", parentId, "by buyer");
        return mapper.toParentView(parent, true);
    }

    // ------------------------------------------------------------------ administration

    @Transactional
    public SellerOrderView resolveDispute(UUID adminId, UUID sellerOrderId, String resolution, String reason) {
        SellerOrder so = sellerOrderRepository.findById(sellerOrderId)
                .orElseThrow(() -> ApiException.notFound("ORDER_NOT_FOUND", "الطلب غير موجود"));
        if (so.getStatus() != OrderStatus.DISPUTED) {
            throw ApiException.conflict("ORDER_INVALID_STATE", "الطلب ليس في حالة نزاع");
        }
        switch (resolution) {
            case "COMPLETED" -> {
                confirmReservations(so.getId());
                so.setStatus(OrderStatus.COMPLETED);
                if (so.getCompletedAt() == null) {
                    so.setCompletedAt(Instant.now());
                }
            }
            case "CANCELLED" -> {
                releaseReservations(so.getId());
                so.setStatus(OrderStatus.CANCELLED);
            }
            case "REFUNDED" -> {
                releaseReservations(so.getId());
                reversePaymentForSellerOrder(so);
                so.setStatus(OrderStatus.REFUNDED);
            }
            default -> throw ApiException.validation("القرار يجب أن يكون COMPLETED أو REFUNDED أو CANCELLED");
        }
        sellerOrderRepository.save(so);
        recomputeParent(so.getParentOrderId());
        auditService.record(adminId, "DISPUTE_RESOLVED", "SellerOrder", so.getId(),
                "resolution=" + resolution + ", reason=" + reason);
        notifyBuyer(so, "تم حل النزاع", "قرار الإدارة: " + resolution);
        notifySeller(so, "تم حل النزاع", "قرار الإدارة: " + resolution);
        return sellerOrderView(so);
    }

    private void reversePaymentForSellerOrder(SellerOrder so) {
        Payment verified = paymentRepository.findByParentOrderIdOrderByAttemptNoAsc(so.getParentOrderId()).stream()
                .filter(p -> p.getStatus() == PaymentStatus.VERIFIED)
                .findFirst().orElse(null);
        if (verified == null) {
            return;
        }
        long sellerNet = so.getSubtotalMinor() - so.getCommissionMinor() + so.getShippingMinor();
        long commission = so.getCommissionMinor();
        long cash = so.getSubtotalMinor() + so.getShippingMinor();
        List<LedgerService.Line> lines = List.of(
                LedgerService.Line.debit(CommerceMapper.sellerPayableAccount(so.getSellerId()), sellerNet),
                LedgerService.Line.debit("COMMISSION_INCOME", commission),
                LedgerService.Line.credit("CASH_CLEARING", cash));
        ledgerService.post("REFUND", verified.getId(), so.getParentOrderId(), so.getSellerId(),
                "رد مبلغ الطلب " + so.getId(), lines, "refund-" + so.getId());
    }

    // ------------------------------------------------------------------ derivation & inventory

    @Transactional
    public void recomputeParent(UUID parentId) {
        ParentOrder parent = parentOrderRepository.findById(parentId).orElse(null);
        if (parent == null) {
            return;
        }
        List<SellerOrder> orders = sellerOrderRepository.findByParentOrderId(parentId);
        if (orders.isEmpty()) {
            return;
        }
        ParentDerivation.Result result = ParentDerivation.derive(orders.stream().map(SellerOrder::getStatus).toList());
        parent.setStatus(result.status());
        parent.setPartiallyFulfilled(result.partiallyFulfilled());
        if (result.status() == OrderStatus.COMPLETED && parent.getCompletedAt() == null) {
            parent.setCompletedAt(Instant.now());
        }
        parentOrderRepository.save(parent);
    }

    private void tryAdvanceToAwaitingPayment(UUID parentId) {
        List<SellerOrder> all = sellerOrderRepository.findByParentOrderId(parentId);
        boolean anyPending = all.stream().anyMatch(o -> o.getStatus() == OrderStatus.PENDING);
        boolean anyAccepted = all.stream().anyMatch(o -> o.getStatus() == OrderStatus.ACCEPTED);
        if (!anyPending && anyAccepted) {
            all.stream().filter(o -> o.getStatus() == OrderStatus.ACCEPTED)
                    .forEach(o -> o.setStatus(OrderStatus.AWAITING_PAYMENT));
            sellerOrderRepository.saveAll(all);
        }
        recomputeParent(parentId);
    }

    @Transactional
    public void releaseReservations(UUID sellerOrderId) {
        List<InventoryReservation> active = reservationRepository
                .findBySellerOrderIdAndStatus(sellerOrderId, ReservationStatus.ACTIVE);
        for (InventoryReservation reservation : active) {
            Inventory inventory = inventoryRepository.lockByProductId(reservation.getProductId())
                    .orElseThrow(() -> ApiException.notFound("INVENTORY_NOT_FOUND", "سجل المخزون غير موجود"));
            inventory.setReservedQty(Math.max(0, inventory.getReservedQty() - reservation.getQuantity()));
            inventoryRepository.save(inventory);
            reservation.setStatus(ReservationStatus.RELEASED);
            reservationRepository.save(reservation);
        }
    }

    @Transactional
    public void confirmReservations(UUID sellerOrderId) {
        List<InventoryReservation> active = reservationRepository
                .findBySellerOrderIdAndStatus(sellerOrderId, ReservationStatus.ACTIVE);
        for (InventoryReservation reservation : active) {
            Inventory inventory = inventoryRepository.lockByProductId(reservation.getProductId())
                    .orElseThrow(() -> ApiException.notFound("INVENTORY_NOT_FOUND", "سجل المخزون غير موجود"));
            inventory.setReservedQty(Math.max(0, inventory.getReservedQty() - reservation.getQuantity()));
            inventory.setSoldQty(inventory.getSoldQty() + reservation.getQuantity());
            inventoryRepository.save(inventory);
            reservation.setStatus(ReservationStatus.CONFIRMED);
            reservationRepository.save(reservation);
        }
    }

    // ------------------------------------------------------------------ helpers

    private ParentOrder requireOwnParent(UUID buyerId, UUID parentId) {
        ParentOrder parent = parentOrderRepository.findById(parentId)
                .orElseThrow(() -> ApiException.notFound("ORDER_NOT_FOUND", "الطلب غير موجود"));
        if (!parent.getBuyerId().equals(buyerId)) {
            throw ApiException.notOwner();
        }
        return parent;
    }

    private SellerProfile requireSeller(UUID userId) {
        return sellerRepository.findByUserId(userId)
                .orElseThrow(() -> ApiException.forbidden("لا يوجد ملف بائع لهذا الحساب"));
    }

    private SellerProfile requireApprovedSeller(UUID userId) {
        SellerProfile profile = requireSeller(userId);
        if (profile.getStatus() != SellerStatus.APPROVED) {
            throw ApiException.forbidden("حساب البائع غير معتمد");
        }
        return profile;
    }

    private SellerOrder requireOwnSellerOrder(SellerProfile profile, UUID sellerOrderId) {
        SellerOrder so = sellerOrderRepository.findById(sellerOrderId)
                .orElseThrow(() -> ApiException.notFound("ORDER_NOT_FOUND", "الطلب غير موجود"));
        if (!so.getSellerId().equals(profile.getId())) {
            throw ApiException.notOwner();
        }
        return so;
    }

    private SellerOrderView sellerOrderView(SellerOrder so) {
        ParentOrder parent = parentOrderRepository.findById(so.getParentOrderId()).orElse(null);
        return mapper.toSellerOrderView(so, parent);
    }

    private void notifyBuyer(SellerOrder so, String title, String body) {
        parentOrderRepository.findById(so.getParentOrderId()).ifPresent(parent ->
                outboxService.enqueue("USER", parent.getBuyerId(), "ORDER_EVENT", new NotificationPayload(
                        parent.getBuyerId(), "ORDER_EVENT", title, body, "SELLER_ORDER", so.getId())));
    }

    private void notifySeller(SellerOrder so, String title, String body) {
        sellerRepository.findById(so.getSellerId()).map(SellerProfile::getUserId).ifPresent(userId ->
                outboxService.enqueue("USER", userId, "ORDER_EVENT", new NotificationPayload(
                        userId, "ORDER_EVENT", title, body, "SELLER_ORDER", so.getId())));
    }

    private void notify(UUID userId, String title, String body, String refType, UUID refId) {
        outboxService.enqueue("USER", userId, "ORDER_EVENT", new NotificationPayload(
                userId, "ORDER_EVENT", title, body, refType, refId));
    }
}
