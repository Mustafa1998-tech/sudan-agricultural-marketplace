package com.sudanmarket.commerce.application;

import com.sudanmarket.commerce.api.CommerceDtos.EarningsView;
import com.sudanmarket.commerce.api.CommerceDtos.SettlementView;
import com.sudanmarket.commerce.domain.LedgerEntryRepository;
import com.sudanmarket.commerce.domain.OrderStatus;
import com.sudanmarket.commerce.domain.SellerOrder;
import com.sudanmarket.commerce.domain.SellerOrderRepository;
import com.sudanmarket.commerce.domain.Settlement;
import com.sudanmarket.commerce.domain.SettlementRepository;
import com.sudanmarket.commerce.domain.SettlementStatus;
import com.sudanmarket.identity.domain.Role;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import com.sudanmarket.shared.outbox.NotificationPayload;
import com.sudanmarket.shared.outbox.OutboxService;
import com.sudanmarket.shared.settings.PlatformSettingsService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SettlementService {

    private static final List<SettlementStatus> PENDING_STATUSES = List.of(
            SettlementStatus.REQUESTED, SettlementStatus.UNDER_REVIEW,
            SettlementStatus.APPROVED, SettlementStatus.PROCESSING);

    private final SettlementRepository settlementRepository;
    private final LedgerEntryRepository ledgerRepository;
    private final SellerOrderRepository sellerOrderRepository;
    private final SellerProfileRepository sellerRepository;
    private final UserRepository userRepository;
    private final PlatformSettingsService settings;
    private final LedgerService ledgerService;
    private final OutboxService outboxService;
    private final AuditService auditService;
    private final CommerceMapper mapper;

    private SellerProfile requireSeller(UUID userId) {
        return sellerRepository.findByUserId(userId)
                .orElseThrow(() -> ApiException.forbidden("لا يوجد ملف بائع لهذا الحساب"));
    }

    public EarningsView earnings(UUID userId) {
        SellerProfile seller = requireSeller(userId);
        long payable = ledgerRepository.balanceForAccount(CommerceMapper.sellerPayableAccount(seller.getId()));
        long pending = settlementRepository.sumAmountBySellerAndStatusIn(seller.getId(), PENDING_STATUSES);
        long available = Math.max(0, payable - pending);
        List<SellerOrder> completed = sellerOrderRepository.findBySellerIdAndStatus(seller.getId(), OrderStatus.COMPLETED);
        long gross = completed.stream().mapToLong(SellerOrder::getSubtotalMinor).sum();
        long commission = completed.stream().mapToLong(SellerOrder::getCommissionMinor).sum();
        return new EarningsView(payable, pending, available, gross, commission, completed.size());
    }

    @Transactional
    public SettlementView request(UUID userId, String notes) {
        SellerProfile seller = requireSeller(userId);
        EarningsView earnings = earnings(userId);
        long min = settings.getLong("settlement_min_minor", 0);
        if (earnings.availableMinor() <= 0 || earnings.availableMinor() < min) {
            throw ApiException.badRequest("SETTLEMENT_EMPTY", "لا يوجد رصيد متاح للتسوية");
        }
        if (settlementRepository.existsBySellerIdAndStatusIn(seller.getId(), PENDING_STATUSES)) {
            throw ApiException.conflict("SETTLEMENT_ALREADY_OPEN", "لديك طلب تسوية مفتوح بالفعل");
        }
        Settlement settlement = new Settlement();
        settlement.setSellerId(seller.getId());
        settlement.setStatus(SettlementStatus.REQUESTED);
        settlement.setAmountMinor(earnings.availableMinor());
        settlement.setNotes(notes);
        settlement.setRequestedBy(userId);
        settlementRepository.save(settlement);
        auditService.record(userId, "SETTLEMENT_REQUESTED", "Settlement", settlement.getId(),
                "amountMinor=" + settlement.getAmountMinor());
        userRepository.findByRole(Role.FINANCIAL_ADMIN).forEach(fin ->
                outboxService.enqueue("USER", fin.getId(), "SETTLEMENT_REQUESTED", new NotificationPayload(
                        fin.getId(), "SETTLEMENT_REQUESTED", "طلب تسوية جديد",
                        "طلب بائع تسوية بمبلغ " + settlement.getAmountMinor() + " قرش",
                        "SETTLEMENT", settlement.getId())));
        return mapper.toSettlementView(settlement);
    }

    public List<SettlementView> sellerSettlements(UUID userId) {
        SellerProfile seller = requireSeller(userId);
        return settlementRepository.findBySellerIdOrderByCreatedAtDesc(seller.getId()).stream()
                .map(mapper::toSettlementView).toList();
    }

    public PageResponse<SettlementView> financeList(String status, int page, int size) {
        PageRequest pageable = PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt"));
        if (status == null || status.isBlank()) {
            return PageResponse.from(settlementRepository.findAllByOrderByCreatedAtDesc(pageable), mapper::toSettlementView);
        }
        SettlementStatus settlementStatus;
        try {
            settlementStatus = SettlementStatus.valueOf(status.toUpperCase());
        } catch (IllegalArgumentException e) {
            throw ApiException.validation("حالة تسوية غير معروفة: " + status);
        }
        return PageResponse.from(settlementRepository.findByStatus(settlementStatus, pageable), mapper::toSettlementView);
    }

    @Transactional
    public SettlementView approve(UUID reviewerId, UUID settlementId) {
        Settlement settlement = require(settlementId);
        if (settlement.getStatus() != SettlementStatus.REQUESTED
                && settlement.getStatus() != SettlementStatus.UNDER_REVIEW) {
            throw ApiException.conflict("SETTLEMENT_INVALID_STATE", "لا يمكن اعتماد التسوية في حالتها الحالية");
        }
        settlement.setStatus(SettlementStatus.APPROVED);
        settlement.setReviewedBy(reviewerId);
        settlement.setReviewedAt(Instant.now());
        settlementRepository.save(settlement);
        auditService.record(reviewerId, "SETTLEMENT_APPROVED", "Settlement", settlementId,
                "amountMinor=" + settlement.getAmountMinor());
        return mapper.toSettlementView(settlement);
    }

    @Transactional
    public SettlementView reject(UUID reviewerId, UUID settlementId, String reason) {
        Settlement settlement = require(settlementId);
        if (settlement.getStatus() != SettlementStatus.REQUESTED
                && settlement.getStatus() != SettlementStatus.UNDER_REVIEW) {
            throw ApiException.conflict("SETTLEMENT_INVALID_STATE", "لا يمكن رفض التسوية في حالتها الحالية");
        }
        settlement.setStatus(SettlementStatus.REJECTED);
        settlement.setRejectionReason(reason);
        settlement.setReviewedBy(reviewerId);
        settlement.setReviewedAt(Instant.now());
        settlementRepository.save(settlement);
        auditService.record(reviewerId, "SETTLEMENT_REJECTED", "Settlement", settlementId, reason);
        notifySeller(settlement, "تم رفض طلب التسوية", "السبب: " + reason);
        return mapper.toSettlementView(settlement);
    }

    @Transactional
    public SettlementView process(UUID reviewerId, UUID settlementId) {
        Settlement settlement = require(settlementId);
        if (settlement.getStatus() != SettlementStatus.APPROVED) {
            throw ApiException.conflict("SETTLEMENT_INVALID_STATE", "يجب اعتماد التسوية أولاً");
        }
        settlement.setStatus(SettlementStatus.PROCESSING);
        settlementRepository.save(settlement);
        auditService.record(reviewerId, "SETTLEMENT_PROCESSING", "Settlement", settlementId, null);
        return mapper.toSettlementView(settlement);
    }

    @Transactional
    public SettlementView complete(UUID reviewerId, UUID settlementId, String transferReference, String transferMethod) {
        Settlement settlement = require(settlementId);
        if (settlement.getStatus() != SettlementStatus.PROCESSING) {
            throw ApiException.conflict("SETTLEMENT_INVALID_STATE", "التسوية ليست قيد التنفيذ");
        }
        settlement.setStatus(SettlementStatus.COMPLETED);
        settlement.setTransferReference(transferReference);
        settlement.setTransferMethod(transferMethod);
        settlement.setPaidAt(Instant.now());
        settlementRepository.save(settlement);

        List<LedgerService.Line> lines = List.of(
                LedgerService.Line.debit(CommerceMapper.sellerPayableAccount(settlement.getSellerId()),
                        settlement.getAmountMinor()),
                LedgerService.Line.credit("CASH_CLEARING", settlement.getAmountMinor()));
        ledgerService.post("SETTLEMENT", settlement.getId(), null, settlement.getSellerId(),
                "تنفيذ تسوية البائع " + settlement.getId(), lines, "settlement-complete-" + settlement.getId());

        auditService.record(reviewerId, "SETTLEMENT_COMPLETED", "Settlement", settlementId,
                "transferReference=" + transferReference);
        notifySeller(settlement, "تم تنفيذ التسوية", "تم تحويل مستحقاتك، مرجع: " + transferReference);
        return mapper.toSettlementView(settlement);
    }

    private Settlement require(UUID id) {
        return settlementRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("SETTLEMENT_NOT_FOUND", "التسوية غير موجودة"));
    }

    private void notifySeller(Settlement settlement, String title, String body) {
        sellerRepository.findById(settlement.getSellerId()).map(SellerProfile::getUserId).ifPresent(userId ->
                outboxService.enqueue("USER", userId, "SETTLEMENT_EVENT", new NotificationPayload(
                        userId, "SETTLEMENT_EVENT", title, body, "SETTLEMENT", settlement.getId())));
    }
}
