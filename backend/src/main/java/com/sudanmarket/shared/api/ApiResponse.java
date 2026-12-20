package com.sudanmarket.shared.api;

import org.slf4j.MDC;

import java.time.Instant;

public record ApiResponse<T>(boolean success, T data, ApiError error, String correlationId, Instant timestamp) {

    public static <T> ApiResponse<T> ok(T data) {
        return new ApiResponse<>(true, data, null, MDC.get("correlationId"), Instant.now());
    }

    public static <T> ApiResponse<T> fail(ApiError error) {
        return new ApiResponse<>(false, null, error, MDC.get("correlationId"), Instant.now());
    }
}
