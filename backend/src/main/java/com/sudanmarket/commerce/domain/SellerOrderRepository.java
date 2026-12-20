package com.sudanmarket.commerce.domain;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface SellerOrderRepository extends JpaRepository<SellerOrder, UUID> {

    List<SellerOrder> findByParentOrderId(UUID parentOrderId);

    Page<SellerOrder> findBySellerIdOrderByCreatedAtDesc(UUID sellerId, Pageable pageable);

    Page<SellerOrder> findBySellerIdAndStatus(UUID sellerId, OrderStatus status, Pageable pageable);

    List<SellerOrder> findBySellerIdAndStatus(UUID sellerId, OrderStatus status);

    List<SellerOrder> findByParentOrderIdAndStatus(UUID parentOrderId, OrderStatus status);
}
