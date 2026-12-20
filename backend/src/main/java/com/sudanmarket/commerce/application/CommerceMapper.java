package com.sudanmarket.commerce.application;

import com.sudanmarket.commerce.api.CommerceDtos.LedgerEntryView;
import com.sudanmarket.commerce.api.CommerceDtos.OrderItemView;
import com.sudanmarket.commerce.api.CommerceDtos.ParentOrderView;
import com.sudanmarket.commerce.api.CommerceDtos.PaymentView;
import com.sudanmarket.commerce.api.CommerceDtos.ReviewView;
import com.sudanmarket.commerce.api.CommerceDtos.SellerOrderView;
import com.sudanmarket.commerce.api.CommerceDtos.SettlementView;
import com.sudanmarket.commerce.domain.LedgerEntry;
import com.sudanmarket.commerce.domain.OrderItem;
import com.sudanmarket.commerce.domain.OrderItemRepository;
import com.sudanmarket.commerce.domain.ParentOrder;
import com.sudanmarket.commerce.domain.Payment;
import com.sudanmarket.commerce.domain.PaymentRepository;
import com.sudanmarket.commerce.domain.Review;
import com.sudanmarket.commerce.domain.SellerOrder;
import com.sudanmarket.commerce.domain.Settlement;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.sellers.domain.Store;
import com.sudanmarket.sellers.domain.StoreRepository;
import com.sudanmarket.shared.storage.FileStorage;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.UUID;

@Component
@RequiredArgsConstructor
public class CommerceMapper {

    private final OrderItemRepository orderItemRepository;
    private final PaymentRepository paymentRepository;
    private final StoreRepository storeRepository;
    private final SellerProfileRepository sellerRepository;
    private final UserRepository userRepository;
    private final FileStorage fileStorage;

    public OrderItemView toItemView(OrderItem i) {
        return new OrderItemView(i.getId(), i.getProductId(), i.getProductName(), i.getUnit(),
                i.getUnitPriceMinor(), i.getQuantity(), i.getLineTotalMinor());
    }

    public SellerOrderView toSellerOrderView(SellerOrder so, ParentOrder parent) {
        String storeName = storeRepository.findById(so.getStoreId()).map(Store::getName).orElse("متجر");
        List<OrderItemView> items = orderItemRepository.findBySellerOrderId(so.getId()).stream()
                .map(this::toItemView).toList();
        return new SellerOrderView(so.getId(), so.getParentOrderId(), so.getSellerId(), so.getStoreId(), storeName,
                so.getStatus(), so.getSubtotalMinor(), so.getCommissionMinor(), so.getCommissionRateBps(),
                so.getShippingMinor(), so.getRejectionReason(), so.getDisputeReason(),
                parent == null ? null : parent.getBuyerName(), parent == null ? null : parent.getBuyerPhone(),
                parent == null ? null : parent.getDeliveryCity(), parent == null ? null : parent.getDeliveryAddress(),
                so.getAcceptedAt(), so.getCompletedAt(), so.getCreatedAt(), items);
    }

    public PaymentView toPaymentView(Payment p) {
        String receipt = p.getReceiptUrl() == null ? null : fileStorage.presign(p.getReceiptUrl());
        return new PaymentView(p.getId(), p.getParentOrderId(), p.getAttemptNo(), p.getStatus(), p.getMethod(),
                p.getAmountMinor(), p.getExternalReference(), receipt, p.getReceiptNotes(),
                p.getSubmittedAt(), p.getVerifiedAt(), p.getRejectionReason());
    }

    public ParentOrderView toParentView(ParentOrder parent, boolean withDetails) {
        if (!withDetails) {
            return new ParentOrderView(parent.getId(), parent.getBuyerId(), parent.getStatus(),
                    parent.isPartiallyFulfilled(), parent.getTotalMinor(), parent.getCommissionTotalMinor(),
                    parent.getShippingTotalMinor(), parent.getPaymentMethod(), parent.getBuyerName(),
                    parent.getBuyerPhone(), parent.getDeliveryCity(), parent.getDeliveryAddress(),
                    parent.getNotes(), parent.getCreatedAt(), parent.getCompletedAt(), List.of(), List.of());
        }
        List<SellerOrderView> sellerOrders = sellerOrderRepositoryView(parent);
        List<PaymentView> payments = paymentRepository.findByParentOrderIdOrderByAttemptNoAsc(parent.getId())
                .stream().map(this::toPaymentView).toList();
        return new ParentOrderView(parent.getId(), parent.getBuyerId(), parent.getStatus(),
                parent.isPartiallyFulfilled(), parent.getTotalMinor(), parent.getCommissionTotalMinor(),
                parent.getShippingTotalMinor(), parent.getPaymentMethod(), parent.getBuyerName(),
                parent.getBuyerPhone(), parent.getDeliveryCity(), parent.getDeliveryAddress(),
                parent.getNotes(), parent.getCreatedAt(), parent.getCompletedAt(), sellerOrders, payments);
    }

    private final com.sudanmarket.commerce.domain.SellerOrderRepository sellerOrderRepository;

    private List<SellerOrderView> sellerOrderRepositoryView(ParentOrder parent) {
        return sellerOrderRepository.findByParentOrderId(parent.getId()).stream()
                .map(so -> toSellerOrderView(so, parent)).toList();
    }

    public ReviewView toReviewView(Review r) {
        String buyerName = userRepository.findById(r.getBuyerId()).map(u -> u.getFullName()).orElse("مشتري");
        return new ReviewView(r.getId(), r.getProductId(), r.getBuyerId(), buyerName, r.getRating(),
                r.getComment(), r.getCreatedAt());
    }

    public SettlementView toSettlementView(Settlement s) {
        String sellerName = sellerRepository.findById(s.getSellerId())
                .map(SellerProfile::getBusinessName).orElse(null);
        return new SettlementView(s.getId(), s.getSellerId(), sellerName, s.getStatus(), s.getAmountMinor(),
                s.getTransferReference(), s.getTransferMethod(), s.getNotes(), s.getRejectionReason(),
                s.getRequestedBy(), s.getReviewedBy(), s.getReviewedAt(), s.getPaidAt(), s.getCreatedAt());
    }

    public LedgerEntryView toLedgerView(LedgerEntry e) {
        return new LedgerEntryView(e.getId(), e.getJournalId(), e.getAccountCode(), e.getDebitMinor(),
                e.getCreditMinor(), e.getReferenceType(), e.getReferenceId(), e.getParentOrderId(),
                e.getSellerId(), e.getDescription(), e.getCreatedAt());
    }

    public static String sellerPayableAccount(UUID sellerId) {
        return "SELLER_PAYABLE:" + sellerId;
    }
}
