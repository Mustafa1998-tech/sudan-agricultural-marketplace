package com.sudanmarket.shared.error;

import org.springframework.http.HttpStatus;

import java.util.Map;

public class ApiException extends RuntimeException {

    private final String code;
    private final HttpStatus status;
    private final Map<String, String> details;

    public ApiException(String code, HttpStatus status, String message) {
        this(code, status, message, null);
    }

    public ApiException(String code, HttpStatus status, String message, Map<String, String> details) {
        super(message);
        this.code = code;
        this.status = status;
        this.details = details;
    }

    public String getCode() {
        return code;
    }

    public HttpStatus getStatus() {
        return status;
    }

    public Map<String, String> getDetails() {
        return details;
    }

    public static ApiException notFound(String code, String message) {
        return new ApiException(code, HttpStatus.NOT_FOUND, message);
    }

    public static ApiException forbidden(String message) {
        return new ApiException("FORBIDDEN_ACCESS", HttpStatus.FORBIDDEN, message);
    }

    public static ApiException notOwner() {
        return new ApiException("FORBIDDEN_NOT_OWNER", HttpStatus.FORBIDDEN, "غير مصرح لك بالوصول إلى هذا المورد");
    }

    public static ApiException conflict(String code, String message) {
        return new ApiException(code, HttpStatus.CONFLICT, message);
    }

    public static ApiException validation(String message) {
        return new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST, message);
    }

    public static ApiException badRequest(String code, String message) {
        return new ApiException(code, HttpStatus.BAD_REQUEST, message);
    }

    public static ApiException unauthorized() {
        return new ApiException("AUTH_UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "يجب تسجيل الدخول");
    }

    public static ApiException internal(String code, String message) {
        return new ApiException(code, HttpStatus.INTERNAL_SERVER_ERROR, message);
    }
}
