package com.sudanmarket.commerce.application;

import com.sudanmarket.commerce.api.CommerceDtos.PaymentView;
import com.sudanmarket.commerce.domain.ParentOrder;
import com.sudanmarket.commerce.domain.ParentOrderRepository;
import com.sudanmarket.commerce.domain.Payment;
import com.sudanmarket.commerce.domain.PaymentRepository;
import com.sudanmarket.commerce.domain.PaymentStatus;
import com.sudanmarket.commerce.domain.ReservationStatus;
import com.sudanmarket.commerce.domain.SellerOrder;
import com.sudanmarket.commerce.domain.SellerOrderRepository;
import com.sudanmarket.identity.domain.Role;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import com.sudanmarket.shared.outbox.NotificationPayload;
import com.sudanmarket.shared.outbox.OutboxService;
import com.sudanmarket.shared.settings.PlatformSettingsService;
import com.sudanmarket.shared.storage.FileStorage;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PaymentService {

    private static final Set<String> SUPPORTED_METHODS = Set.of("BANK_TRANSFER", "WALLET_TRANSFER");

    private final PaymentRepository paymentRepository;
    private final ParentOrderRepository parentOrderRepository;
    private final SellerOrderRepository sellerOrderRepository;
    private final com.sudanmarket.commerce.domain.InventoryReservationRepository reservationRepository;
    private final UserRepository userRepository;
    private final PlatformSettingsService settings;
    private final FileStorage fileStorage;
    private final OutboxService outboxService;
    private final AuditService auditService;
    private final LedgerService ledgerService;
    private final OrderService orderService;
    private final CommerceMapper mapper;

    @Transactional
    public PaymentView submitReceipt(UUID buyerId, UUID parentId, MultipartFile file, String reference,
                                     Long amountMinor, String method, String notes) {
        ParentOrder parent = parentOrderRepository.findById(parentId)
                .orElseThrow(() -> ApiException.notFound("ORDER_NOT_FOUND", "الطلب غير موجود"));
        if (!parent.getBuyerId().equals(buyerId)) {
            throw ApiException.notOwner();
        }
        if (parent.getStatus() == com.sudanmarket.commerce.domain.OrderStatus.PAID
                || parent.getStatus() == com.sudanmarket.commerce.domain.OrderStatus.COMPLETED
                || parent.getStatus() == com.sudanmarket.commerce.domain.OrderStatus.CANCELLED
                || parent.getStatus() == com.sudanmarket.commerce.domain.OrderStatus.REFUNDED) {
            throw ApiException.conflict("PAYMENT_NOT_ALLOWED", "لا يمكن رفع إيصال لهذا الطلب في حالته الحالية");
        }
        if (method == null || !SUPPORTED_METHODS.contains(method)) {
            throw ApiException.badRequest("PAYMENT_METHOD_UNSUPPORTED", "طريقة الدفع غير مدعومة");
        }
        Payment latest = paymentRepository.findFirstByParentOrderIdOrderByAttemptNoDesc(parentId).orElse(null);
        if (latest != null) {
            switch (latest.getStatus()) {
                case VERIFIED -> throw ApiException.conflict("PAYMENT_ALREADY_VERIFIED", "تم اعتماد الدفع مسبقاً");
                case PENDING_VERIFICATION -> throw ApiException.conflict("PAYMENT_ALREADY_SUBMITTED",
                        "الإيصال قيد المراجعة، انتظر قرار المسؤول المالي");
                case REFUNDED, PARTIALLY_REFUNDED -> throw ApiException.conflict("PAYMENT_NOT_ALLOWED",
                        "لا يمكن رفع إيصال جديد لهذا الطلب");
                default -> {
                }
            }
        }
        if (amountMinor != null && amountMinor != parent.getTotalMinor()) {
            throw ApiException.badRequest("PAYMENT_AMOUNT_MISMATCH", "المبلغ المعلن لا يطابق إجمالي الطلب");
        }
        String ref = reference == null || reference.isBlank() ? null : reference.trim();
        if (ref != null && paymentRepository.existsByExternalReferenceAndStatusNotIn(ref,
                List.of(PaymentStatus.REJECTED, PaymentStatus.FAILED))) {
            throw ApiException.conflict("PAYMENT_REFERENCE_DUPLICATE", "مرجع الدفع مستخدم في عملية أخرى");
        }
        String receiptKey = fileStorage.store(file, "receipts");

        Payment payment;
        if (latest != null && latest.getStatus() == PaymentStatus.INITIATED) {
            payment = latest;
        } else {
            payment = new Payment();
            payment.setParentOrderId(parentId);
            payment.setAttemptNo(latest == null ? 1 : latest.getAttemptNo() + 1);
            payment.setAmountMinor(parent.getTotalMinor());
        }
        payment.setMethod(method);
        payment.setExternalReference(ref);
        payment.setReceiptUrl(receiptKey);
        payment.setReceiptNotes(notes);
        payment.setStatus(PaymentStatus.PENDING_VERIFICATION);
        payment.setSubmittedBy(buyerId);
        payment.setSubmittedAt(Instant.now());
        payment.setRejectionReason(null);
        paymentRepository.save(payment);

        int graceHours = settings.getInt("payment_verification_grace_hours", 48);
        Instant newExpiry = Instant.now().plus(graceHours, ChronoUnit.HOURS);
        reservationRepository.findByParentAndStatus(parentId, ReservationStatus.ACTIVE).forEach(r -> {
            if (r.getExpiresAt().isBefore(newExpiry)) {
                r.setExpiresAt(newExpiry);
                reservationRepository.save(r);
            }
        });

        auditService.record(buyerId, "PAYMENT_RECEIPT_SUBMITTED", "Payment", payment.getId(),
                "reference=" + ref);
        userRepository.findByRole(Role.FINANCIAL_ADMIN).forEach(fin ->
                outboxService.enqueue("USER", fin.getId(), "PAYMENT_PENDING_VERIFICATION",
                        new NotificationPayload(fin.getId(), "PAYMENT_PENDING_VERIFICATION",
                                "إيصال دفع بانتظار المراجعة",
                                "قدم المشتري إيصال دفع للطلب " + parentId, "PAYMENT", payment.getId())));
        return mapper.toPaymentView(payment);
    }

    public PageResponse<PaymentView> list(String status, int page, int size) {
        PageRequest pageable = PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt"));
        if (status == null || status.isBlank()) {
            return PageResponse.from(paymentRepository.findAllByOrderByCreatedAtDesc(pageable), mapper::toPaymentView);
        }
        PaymentStatus paymentStatus;
        try {
            paymentStatus = PaymentStatus.valueOf(status.toUpperCase());
        } catch (IllegalArgumentException e) {
            throw ApiException.validation("حالة دفع غير معروفة: " + status);
        }
        return PageResponse.from(paymentRepository.findByStatus(paymentStatus, pageable), mapper::toPaymentView);
    }

    public String receiptUrl(UUID paymentId) {
        Payment payment = paymentRepository.findById(paymentId)
                .orElseThrow(() -> ApiException.notFound("PAYMENT_NOT_FOUND", "الدفع غير موجود"));
        if (payment.getReceiptUrl() == null) {
            throw ApiException.notFound("RECEIPT_NOT_FOUND", "لا يوجد إيصال مرفوع");
        }
        return fileStorage.presign(payment.getReceiptUrl());
    }

    @Transactional
    public PaymentView verify(UUID financeUserId, UUID paymentId) {
        Payment payment = paymentRepository.lockById(paymentId)
                .orElseThrow(() -> ApiException.notFound("PAYMENT_NOT_FOUND", "الدفع غير موجود"));
        if (payment.getStatus() != PaymentStatus.PENDING_VERIFICATION) {
            throw ApiException.conflict("PAYMENT_INVALID_STATE", "الإيصال ليس بانتظار المراجعة");
        }
        ParentOrder parent = parentOrderRepository.findById(payment.getParentOrderId())
                .orElseThrow(() -> ApiException.notFound("ORDER_NOT_FOUND", "الطلب غير موجود"));
        if (parent.getStatus() == com.sudanmarket.commerce.domain.OrderStatus.CANCELLED
                || parent.getStatus() == com.sudanmarket.commerce.domain.OrderStatus.REFUNDED) {
            throw ApiException.conflict("PAYMENT_NOT_ALLOWED", "الطلب ملغى");
        }
        if (payment.getAmountMinor() != parent.getTotalMinor()) {
            throw ApiException.conflict("PAYMENT_AMOUNT_MISMATCH", "مبلغ الدفع لا يطابق إجمالي الطلب");
        }
        List<SellerOrder> orders = sellerOrderRepository.findByParentOrderId(parent.getId());
        boolean allAccepted = orders.stream().allMatch(o ->
                o.getStatus() == com.sudanmarket.commerce.domain.OrderStatus.ACCEPTED
                        || o.getStatus() == com.sudanmarket.commerce.domain.OrderStatus.AWAITING_PAYMENT);
        if (!allAccepted) {
            throw ApiException.conflict("ORDER_NOT_READY_FOR_PAYMENT",
                    "يجب قبول كل الطلبات الفرعية (أو معالجة المرفوضة) قبل اعتماد الدفع");
        }

        List<LedgerService.Line> lines = new ArrayList<>();
        lines.add(LedgerService.Line.debit("CASH_CLEARING", parent.getTotalMinor()));
        for (SellerOrder so : orders) {
            long sellerNet = so.getSubtotalMinor() - so.getCommissionMinor() + so.getShippingMinor();
            if (sellerNet > 0) {
                lines.add(LedgerService.Line.credit(CommerceMapper.sellerPayableAccount(so.getSellerId()), sellerNet));
            }
        }
        if (parent.getCommissionTotalMinor() > 0) {
            lines.add(LedgerService.Line.credit("COMMISSION_INCOME", parent.getCommissionTotalMinor()));
        }

        payment.setStatus(PaymentStatus.VERIFIED);
        payment.setVerifiedBy(financeUserId);
        payment.setVerifiedAt(Instant.now());
        paymentRepository.save(payment);

        orders.forEach(so -> so.setStatus(com.sudanmarket.commerce.domain.OrderStatus.PAID));
        sellerOrderRepository.saveAll(orders);
        orderService.recomputeParent(parent.getId());

        ledgerService.post("PAYMENT", payment.getId(), parent.getId(), null,
                "اعتماد دفع الطلب " + parent.getId(), lines, "payment-verify-" + payment.getId());

        auditService.record(financeUserId, "PAYMENT_VERIFIED", "Payment", payment.getId(),
                "amountMinor=" + parent.getTotalMinor());
        outboxService.enqueue("USER", parent.getBuyerId(), "PAYMENT_VERIFIED",
                new NotificationPayload(parent.getBuyerId(), "PAYMENT_VERIFIED", "تم اعتماد دفعتك",
                        "تم اعتماد الدفع للطلب " + parent.getId(), "PARENT_ORDER", parent.getId()));
        orders.forEach(so -> sellerOrderRepository.findById(so.getId()).ifPresent(o ->
                orderService.recomputeParent(o.getParentOrderId())));
        return mapper.toPaymentView(payment);
    }

    @Transactional
    public PaymentView reject(UUID financeUserId, UUID paymentId, String reason) {
        Payment payment = paymentRepository.lockById(paymentId)
                .orElseThrow(() -> ApiException.notFound("PAYMENT_NOT_FOUND", "الدفع غير موجود"));
        if (payment.getStatus() != PaymentStatus.PENDING_VERIFICATION) {
            throw ApiException.conflict("PAYMENT_INVALID_STATE", "الإيصال ليس بانتظار المراجعة");
        }
        payment.setStatus(PaymentStatus.REJECTED);
        payment.setRejectionReason(reason);
        payment.setVerifiedBy(financeUserId);
        payment.setVerifiedAt(Instant.now());
        paymentRepository.save(payment);
        auditService.record(financeUserId, "PAYMENT_REJECTED", "Payment", payment.getId(), reason);
        parentOrderRepository.findById(payment.getParentOrderId()).ifPresent(parent ->
                outboxService.enqueue("USER", parent.getBuyerId(), "PAYMENT_REJECTED",
                        new NotificationPayload(parent.getBuyerId(), "PAYMENT_REJECTED", "تم رفض إيصال الدفع",
                                "السبب: " + reason + " — يمكنك رفع إيصال جديد", "PAYMENT", payment.getId())));
        return mapper.toPaymentView(payment);
    }
}
