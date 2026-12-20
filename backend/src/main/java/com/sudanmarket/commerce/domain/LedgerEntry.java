package com.sudanmarket.commerce.domain;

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

/**
 * Append-only double-entry ledger line. Rows are never updated or deleted
 * (enforced by a database trigger as well); corrections use reversal entries.
 */
@Entity
@Table(name = "ledger_entries")
@Getter
@Setter
@NoArgsConstructor
public class LedgerEntry {

    @Id
    @GeneratedValue
    private UUID id;

    @Column(nullable = false)
    private UUID journalId;

    @Column(nullable = false, length = 128)
    private String accountCode;

    @Column(nullable = false)
    private long debitMinor;

    @Column(nullable = false)
    private long creditMinor;

    @Column(nullable = false, length = 64)
    private String referenceType;

    private UUID referenceId;

    private UUID parentOrderId;

    private UUID sellerId;

    @Column(columnDefinition = "text")
    private String description;

    @Column(nullable = false, length = 255, unique = true)
    private String idempotencyKey;

    @Column(nullable = false, updatable = false)
    private Instant createdAt = Instant.now();
}
