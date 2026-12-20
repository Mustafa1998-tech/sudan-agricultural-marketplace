package com.sudanmarket.commerce.domain;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface ParentOrderRepository extends JpaRepository<ParentOrder, UUID> {

    Optional<ParentOrder> findByBuyerIdAndIdempotencyKey(UUID buyerId, String idempotencyKey);

    Page<ParentOrder> findByBuyerIdOrderByCreatedAtDesc(UUID buyerId, Pageable pageable);

    Page<ParentOrder> findAllByOrderByCreatedAtDesc(Pageable pageable);
}
