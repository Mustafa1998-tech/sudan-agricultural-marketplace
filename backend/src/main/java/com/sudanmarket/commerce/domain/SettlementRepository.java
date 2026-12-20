package com.sudanmarket.commerce.domain;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface SettlementRepository extends JpaRepository<Settlement, UUID> {

    Page<Settlement> findByStatus(SettlementStatus status, Pageable pageable);

    Page<Settlement> findAllByOrderByCreatedAtDesc(Pageable pageable);

    List<Settlement> findBySellerIdOrderByCreatedAtDesc(UUID sellerId);

    boolean existsBySellerIdAndStatusIn(UUID sellerId, Collection<SettlementStatus> statuses);

    @Query("select coalesce(sum(s.amountMinor), 0) from Settlement s where s.sellerId = :sellerId and s.status in :statuses")
    long sumAmountBySellerAndStatusIn(@Param("sellerId") UUID sellerId, @Param("statuses") Collection<SettlementStatus> statuses);
}
