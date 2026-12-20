package com.sudanmarket.jobs;

import com.sudanmarket.catalog.domain.Inventory;
import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.commerce.application.OrderService;
import com.sudanmarket.commerce.domain.InventoryReservation;
import com.sudanmarket.commerce.domain.InventoryReservationRepository;
import com.sudanmarket.commerce.domain.OrderStatus;
import com.sudanmarket.commerce.domain.ReservationStatus;
import com.sudanmarket.commerce.domain.SellerOrder;
import com.sudanmarket.commerce.domain.SellerOrderRepository;
import com.sudanmarket.shared.audit.AuditService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Component
@ConditionalOnProperty(name = "app.scheduling.enabled", havingValue = "true")
@RequiredArgsConstructor
@Slf4j
public class ReservationExpiryJob {

    private final InventoryReservationRepository reservationRepository;
    private final InventoryRepository inventoryRepository;
    private final SellerOrderRepository sellerOrderRepository;
    private final OrderService orderService;
    private final AuditService auditService;

    @Scheduled(fixedDelayString = "${app.jobs.reservation-delay-ms:30000}")
    @Transactional
    public void expireReservations() {
        List<InventoryReservation> expired = reservationRepository
                .findTop200ByStatusAndExpiresAtBeforeOrderByExpiresAtAsc(ReservationStatus.ACTIVE, Instant.now());
        Set<UUID> touched = new HashSet<>();
        for (InventoryReservation reservation : expired) {
            SellerOrder so = sellerOrderRepository.findById(reservation.getSellerOrderId()).orElse(null);
            boolean prePayment = so != null && (so.getStatus() == OrderStatus.PENDING
                    || so.getStatus() == OrderStatus.ACCEPTED
                    || so.getStatus() == OrderStatus.AWAITING_PAYMENT);
            if (!prePayment) {
                // Never release stock that backs a paid order; extend instead.
                reservation.setExpiresAt(Instant.now().plus(1, ChronoUnit.DAYS));
                reservationRepository.save(reservation);
                continue;
            }
            inventoryRepository.lockByProductId(reservation.getProductId()).ifPresent(inv -> {
                inv.setReservedQty(Math.max(0, inv.getReservedQty() - reservation.getQuantity()));
                inventoryRepository.save(inv);
            });
            reservation.setStatus(ReservationStatus.EXPIRED);
            reservationRepository.save(reservation);
            touched.add(reservation.getSellerOrderId());
        }
        for (UUID sellerOrderId : touched) {
            SellerOrder so = sellerOrderRepository.findById(sellerOrderId).orElse(null);
            if (so == null) {
                continue;
            }
            boolean prePayment = so.getStatus() == OrderStatus.PENDING || so.getStatus() == OrderStatus.ACCEPTED
                    || so.getStatus() == OrderStatus.AWAITING_PAYMENT;
            if (!prePayment) {
                continue;
            }
            boolean stillActive = !reservationRepository
                    .findBySellerOrderIdAndStatus(sellerOrderId, ReservationStatus.ACTIVE).isEmpty();
            if (!stillActive) {
                so.setStatus(OrderStatus.CANCELLED);
                sellerOrderRepository.save(so);
                orderService.recomputeParent(so.getParentOrderId());
                auditService.record(null, "RESERVATION_EXPIRED", "SellerOrder", sellerOrderId,
                        "auto-cancelled after reservation expiry");
                log.info("Seller order {} auto-cancelled: reservation expired", sellerOrderId);
            }
        }
    }
}
