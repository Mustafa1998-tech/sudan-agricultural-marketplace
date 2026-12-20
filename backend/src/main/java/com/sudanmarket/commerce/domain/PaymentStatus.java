package com.sudanmarket.commerce.domain;

public enum PaymentStatus {
    INITIATED,
    PENDING_VERIFICATION,
    VERIFIED,
    FAILED,
    REJECTED,
    EXPIRED,
    REFUNDED,
    PARTIALLY_REFUNDED
}
