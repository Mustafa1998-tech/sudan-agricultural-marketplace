package com.sudanmarket.commerce.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EntityListeners;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.annotation.LastModifiedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "parent_orders")
@Getter
@Setter
@NoArgsConstructor
@EntityListeners(AuditingEntityListener.class)
public class ParentOrder {

    @Id
    @GeneratedValue
    private UUID id;

    @Column(name = "buyer_id", nullable = false)
    private UUID buyerId;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 24)
    private OrderStatus status = OrderStatus.PENDING;

    @Column(nullable = false)
    private boolean partiallyFulfilled = false;

    @Column(name = "total_minor", nullable = false)
    private long totalMinor;

    @Column(name = "commission_total_minor", nullable = false)
    private long commissionTotalMinor;

    @Column(name = "shipping_total_minor", nullable = false)
    private long shippingTotalMinor;

    @Column(name = "payment_method", length = 24)
    private String paymentMethod;

    @Column(name = "buyer_name", length = 255)
    private String buyerName;

    @Column(name = "buyer_phone", length = 32)
    private String buyerPhone;

    @Column(name = "delivery_city", length = 128)
    private String deliveryCity;

    @Column(name = "delivery_address", columnDefinition = "text")
    private String deliveryAddress;

    @Column(columnDefinition = "text")
    private String notes;

    @Column(name = "idempotency_key", nullable = false, length = 128)
    private String idempotencyKey;

    @CreatedDate
    @Column(nullable = false, updatable = false)
    private Instant createdAt;

    @LastModifiedDate
    @Column(nullable = false)
    private Instant updatedAt;

    private Instant completedAt;
}
