package com.sudanmarket.catalog.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "stock_adjustments")
@Getter
@Setter
@NoArgsConstructor
public class StockAdjustment {

    @Id
    @GeneratedValue
    private UUID id;

    @Column(name = "product_id", nullable = false)
    private UUID productId;

    @Column(name = "delta_qty", nullable = false)
    private long deltaQty;

    @Column(nullable = false, columnDefinition = "text")
    private String reason;

    @Column(name = "adjusted_by", nullable = false)
    private UUID adjustedBy;

    @Column(nullable = false)
    private Instant createdAt = Instant.now();
}
