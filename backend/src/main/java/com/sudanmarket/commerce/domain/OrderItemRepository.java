package com.sudanmarket.commerce.domain;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface OrderItemRepository extends JpaRepository<OrderItem, UUID> {

    List<OrderItem> findBySellerOrderId(UUID sellerOrderId);

    List<OrderItem> findBySellerOrderIdIn(Collection<UUID> sellerOrderIds);

    @Query("""
            select distinct oi.productId from OrderItem oi
            where oi.sellerOrderId in (
                select so.id from SellerOrder so
                where so.status = :status
                  and so.parentOrderId in (select po.id from ParentOrder po where po.buyerId = :buyerId))
            """)
    List<UUID> findPurchasedProductIds(@Param("buyerId") UUID buyerId, @Param("status") OrderStatus status);
}
