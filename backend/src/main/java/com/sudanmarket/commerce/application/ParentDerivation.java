package com.sudanmarket.commerce.application;

import com.sudanmarket.commerce.domain.OrderStatus;

import java.util.EnumMap;
import java.util.List;
import java.util.Map;

/**
 * Derives the Parent Order status from its Seller Orders. The Parent Order is never
 * accepted/rejected directly by a seller - only Seller Orders are.
 */
public final class ParentDerivation {

    private static final Map<OrderStatus, Integer> PROGRESS_RANK = new EnumMap<>(OrderStatus.class);

    static {
        PROGRESS_RANK.put(OrderStatus.PENDING, 0);
        PROGRESS_RANK.put(OrderStatus.ACCEPTED, 1);
        PROGRESS_RANK.put(OrderStatus.AWAITING_PAYMENT, 2);
        PROGRESS_RANK.put(OrderStatus.PAID, 3);
        PROGRESS_RANK.put(OrderStatus.PREPARING, 4);
        PROGRESS_RANK.put(OrderStatus.READY_FOR_DELIVERY, 5);
        PROGRESS_RANK.put(OrderStatus.IN_DELIVERY, 6);
    }

    private ParentDerivation() {
    }

    public record Result(OrderStatus status, boolean partiallyFulfilled) {
    }

    public static Result derive(List<OrderStatus> statuses) {
        if (statuses == null || statuses.isEmpty()) {
            return new Result(OrderStatus.PENDING, false);
        }
        if (statuses.contains(OrderStatus.DISPUTED)) {
            return new Result(OrderStatus.DISPUTED, false);
        }
        boolean allCompleted = statuses.stream().allMatch(s -> s == OrderStatus.COMPLETED);
        if (allCompleted) {
            return new Result(OrderStatus.COMPLETED, false);
        }
        boolean allTerminal = statuses.stream().allMatch(OrderStatus::isTerminal);
        if (allTerminal) {
            boolean anyCompleted = statuses.contains(OrderStatus.COMPLETED);
            if (anyCompleted) {
                return new Result(OrderStatus.COMPLETED, true);
            }
            boolean allRefunded = statuses.stream().allMatch(s -> s == OrderStatus.REFUNDED);
            if (allRefunded) {
                return new Result(OrderStatus.REFUNDED, false);
            }
            return new Result(OrderStatus.CANCELLED, false);
        }
        OrderStatus leastProgressed = statuses.stream()
                .filter(s -> !s.isTerminal())
                .min((a, b) -> Integer.compare(PROGRESS_RANK.getOrDefault(a, 99), PROGRESS_RANK.getOrDefault(b, 99)))
                .orElse(OrderStatus.PENDING);
        return new Result(leastProgressed, false);
    }
}
