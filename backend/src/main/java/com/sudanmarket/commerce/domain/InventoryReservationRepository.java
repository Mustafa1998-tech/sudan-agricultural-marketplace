package com.sudanmarket.commerce.domain;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface InventoryReservationRepository extends JpaRepository<InventoryReservation, UUID> {

    List<InventoryReservation> findBySellerOrderIdAndStatus(UUID sellerOrderId, ReservationStatus status);

    List<InventoryReservation> findBySellerOrderIdInAndStatus(Collection<UUID> sellerOrderIds, ReservationStatus status);

    List<InventoryReservation> findTop200ByStatusAndExpiresAtBeforeOrderByExpiresAtAsc(ReservationStatus status, Instant cutoff);

    @Query("""
            select r from InventoryReservation r
            where r.sellerOrderId in (select so.id from SellerOrder so where so.parentOrderId = :parentId)
              and r.status = :status
            """)
    List<InventoryReservation> findByParentAndStatus(@Param("parentId") UUID parentId,
                                                     @Param("status") ReservationStatus status);
}
