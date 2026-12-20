package com.sudanmarket.commerce.domain;

public enum OrderStatus {
    PENDING,
    ACCEPTED,
    REJECTED,
    AWAITING_PAYMENT,
    PAID,
    PREPARING,
    READY_FOR_DELIVERY,
    IN_DELIVERY,
    COMPLETED,
    CANCELLED,
    REFUNDED,
    DISPUTED;

    public boolean isTerminal() {
        return this == COMPLETED || this == REJECTED || this == CANCELLED || this == REFUNDED;
    }
}
