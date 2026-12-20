package com.sudanmarket.shared.audit;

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
@Table(name = "audit_logs")
@Getter
@Setter
@NoArgsConstructor
public class AuditLog {

    @Id
    @GeneratedValue
    private UUID id;

    private UUID actorUserId;

    @Column(nullable = false)
    private String action;

    private String entityType;

    private UUID entityId;

    @Column(columnDefinition = "text")
    private String details;

    private String ipAddress;

    @Column(nullable = false, updatable = false)
    private Instant createdAt = Instant.now();
}
