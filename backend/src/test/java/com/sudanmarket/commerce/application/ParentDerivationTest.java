package com.sudanmarket.commerce.application;

import com.sudanmarket.commerce.domain.OrderStatus;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ParentDerivationTest {

    @Test
    void emptyReturnsPending() {
        ParentDerivation.Result result = ParentDerivation.derive(List.of());
        assertEquals(OrderStatus.PENDING, result.status());
        assertFalse(result.partiallyFulfilled());
    }

    @Test
    void allCompletedReturnsCompleted() {
        ParentDerivation.Result result = ParentDerivation.derive(
                List.of(OrderStatus.COMPLETED, OrderStatus.COMPLETED));
        assertEquals(OrderStatus.COMPLETED, result.status());
        assertFalse(result.partiallyFulfilled());
    }

    @Test
    void disputeHasPrecedence() {
        ParentDerivation.Result result = ParentDerivation.derive(
                List.of(OrderStatus.COMPLETED, OrderStatus.DISPUTED));
        assertEquals(OrderStatus.DISPUTED, result.status());
    }

    @Test
    void mixedTerminalWithCompletedIsPartiallyFulfilled() {
        ParentDerivation.Result result = ParentDerivation.derive(
                List.of(OrderStatus.COMPLETED, OrderStatus.REJECTED));
        assertEquals(OrderStatus.COMPLETED, result.status());
        assertTrue(result.partiallyFulfilled());
    }

    @Test
    void allRejectedIsCancelled() {
        ParentDerivation.Result result = ParentDerivation.derive(
                List.of(OrderStatus.REJECTED, OrderStatus.CANCELLED));
        assertEquals(OrderStatus.CANCELLED, result.status());
    }

    @Test
    void allRefundedIsRefunded() {
        ParentDerivation.Result result = ParentDerivation.derive(
                List.of(OrderStatus.REFUNDED, OrderStatus.REFUNDED));
        assertEquals(OrderStatus.REFUNDED, result.status());
    }

    @Test
    void leastProgressedNonTerminalWins() {
        assertEquals(OrderStatus.PENDING, ParentDerivation.derive(
                List.of(OrderStatus.PAID, OrderStatus.PENDING)).status());
        assertEquals(OrderStatus.AWAITING_PAYMENT, ParentDerivation.derive(
                List.of(OrderStatus.PAID, OrderStatus.AWAITING_PAYMENT)).status());
        assertEquals(OrderStatus.PREPARING, ParentDerivation.derive(
                List.of(OrderStatus.IN_DELIVERY, OrderStatus.PREPARING)).status());
    }

    @Test
    void singleInDelivery() {
        assertEquals(OrderStatus.IN_DELIVERY, ParentDerivation.derive(
                List.of(OrderStatus.IN_DELIVERY)).status());
    }
}
