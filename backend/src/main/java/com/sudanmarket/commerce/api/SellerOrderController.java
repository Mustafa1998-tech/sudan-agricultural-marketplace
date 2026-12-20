package com.sudanmarket.commerce.api;

import com.sudanmarket.commerce.api.CommerceDtos.DisputeRequest;
import com.sudanmarket.commerce.api.CommerceDtos.RejectRequest;
import com.sudanmarket.commerce.api.CommerceDtos.SellerOrderView;
import com.sudanmarket.commerce.application.OrderService;
import com.sudanmarket.commerce.domain.OrderStatus;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
@RequiredArgsConstructor
public class SellerOrderController {

    private final OrderService orderService;
    private final CurrentUserService currentUser;

    // ---------------------------------------------------------- buyer actions
    @PostMapping("/seller-orders/{id}/confirm-receipt")
    @PreAuthorize("hasRole('BUYER')")
    public ApiResponse<SellerOrderView> confirmReceipt(@PathVariable UUID id) {
        return ApiResponse.ok(orderService.confirmReceipt(currentUser.getUserId(), id));
    }

    @PostMapping("/seller-orders/{id}/dispute")
    @PreAuthorize("hasAnyRole('BUYER','SELLER')")
    public ApiResponse<SellerOrderView> dispute(@PathVariable UUID id, @Valid @RequestBody DisputeRequest request) {
        return ApiResponse.ok(orderService.dispute(currentUser.getUserId(), id, request.reason()));
    }

    // ---------------------------------------------------------- seller actions
    @GetMapping("/seller/orders")
    @PreAuthorize("hasRole('SELLER')")
    public ApiResponse<PageResponse<SellerOrderView>> sellerOrders(@RequestParam(required = false) OrderStatus status,
                                                                   @RequestParam(defaultValue = "0") int page,
                                                                   @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(orderService.sellerOrders(currentUser.getUserId(), status, page, size));
    }

    @PostMapping("/seller/orders/{id}/accept")
    @PreAuthorize("hasRole('SELLER')")
    public ApiResponse<SellerOrderView> accept(@PathVariable UUID id) {
        return ApiResponse.ok(orderService.accept(currentUser.getUserId(), id));
    }

    @PostMapping("/seller/orders/{id}/reject")
    @PreAuthorize("hasRole('SELLER')")
    public ApiResponse<SellerOrderView> reject(@PathVariable UUID id, @Valid @RequestBody RejectRequest request) {
        return ApiResponse.ok(orderService.reject(currentUser.getUserId(), id, request.reason()));
    }

    @PostMapping("/seller/orders/{id}/preparing")
    @PreAuthorize("hasRole('SELLER')")
    public ApiResponse<SellerOrderView> preparing(@PathVariable UUID id) {
        return ApiResponse.ok(orderService.markPreparing(currentUser.getUserId(), id));
    }

    @PostMapping("/seller/orders/{id}/ready")
    @PreAuthorize("hasRole('SELLER')")
    public ApiResponse<SellerOrderView> ready(@PathVariable UUID id) {
        return ApiResponse.ok(orderService.markReady(currentUser.getUserId(), id));
    }

    @PostMapping("/seller/orders/{id}/in-delivery")
    @PreAuthorize("hasRole('SELLER')")
    public ApiResponse<SellerOrderView> inDelivery(@PathVariable UUID id) {
        return ApiResponse.ok(orderService.markInDelivery(currentUser.getUserId(), id));
    }
}
