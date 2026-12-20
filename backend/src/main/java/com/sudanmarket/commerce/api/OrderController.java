package com.sudanmarket.commerce.api;

import com.sudanmarket.commerce.api.CommerceDtos.CheckoutRequest;
import com.sudanmarket.commerce.api.CommerceDtos.ParentOrderView;
import com.sudanmarket.commerce.api.CommerceDtos.PaymentView;
import com.sudanmarket.commerce.application.CheckoutService;
import com.sudanmarket.commerce.application.OrderService;
import com.sudanmarket.commerce.application.PaymentService;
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
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/orders")
@RequiredArgsConstructor
@PreAuthorize("hasRole('BUYER')")
public class OrderController {

    private final CheckoutService checkoutService;
    private final OrderService orderService;
    private final PaymentService paymentService;
    private final CurrentUserService currentUser;

    @PostMapping("/checkout")
    public ApiResponse<ParentOrderView> checkout(@RequestHeader(value = "Idempotency-Key", required = false) String key,
                                                 @Valid @RequestBody CheckoutRequest request) {
        return ApiResponse.ok(checkoutService.checkout(currentUser.getUserId(), key, request));
    }

    @GetMapping
    public ApiResponse<PageResponse<ParentOrderView>> orders(@RequestParam(defaultValue = "0") int page,
                                                             @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(orderService.buyerOrders(currentUser.getUserId(), page, size));
    }

    @GetMapping("/{id}")
    public ApiResponse<ParentOrderView> order(@PathVariable UUID id) {
        return ApiResponse.ok(orderService.buyerOrder(currentUser.getUserId(), id));
    }

    @PostMapping("/{id}/cancel")
    public ApiResponse<ParentOrderView> cancel(@PathVariable UUID id) {
        return ApiResponse.ok(orderService.cancelParent(currentUser.getUserId(), id));
    }

    @PostMapping("/{id}/receipt")
    public ApiResponse<PaymentView> submitReceipt(@PathVariable UUID id,
                                                  @RequestParam(value = "file", required = false) MultipartFile file,
                                                  @RequestParam(required = false) String reference,
                                                  @RequestParam(required = false) Long amountMinor,
                                                  @RequestParam(required = false) String method,
                                                  @RequestParam(required = false) String notes) {
        return ApiResponse.ok(paymentService.submitReceipt(currentUser.getUserId(), id, file, reference,
                amountMinor, method, notes));
    }
}
