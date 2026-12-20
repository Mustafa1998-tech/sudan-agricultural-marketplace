package com.sudanmarket.administration.api;

import com.sudanmarket.administration.application.AdminOpsService;
import com.sudanmarket.catalog.api.CatalogDtos.ProductView;
import com.sudanmarket.commerce.api.CommerceDtos.DisputeResolveRequest;
import com.sudanmarket.commerce.api.CommerceDtos.ParentOrderView;
import com.sudanmarket.commerce.api.CommerceDtos.RejectRequest;
import com.sudanmarket.commerce.api.CommerceDtos.SellerOrderView;
import com.sudanmarket.sellers.api.SellerDtos.SellerProfileView;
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
@RequestMapping("/api/v1/admin")
@RequiredArgsConstructor
@PreAuthorize("hasAnyRole('OPERATIONS_ADMIN','PLATFORM_ADMIN')")
public class AdminOpsController {

    private final AdminOpsService adminOpsService;
    private final CurrentUserService currentUser;

    @GetMapping("/sellers")
    public ApiResponse<PageResponse<SellerProfileView>> sellers(@RequestParam(required = false) String status,
                                                                @RequestParam(defaultValue = "0") int page,
                                                                @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(adminOpsService.sellerQueue(status, page, size));
    }

    @PostMapping("/sellers/{id}/approve")
    public ApiResponse<SellerProfileView> approveSeller(@PathVariable UUID id) {
        return ApiResponse.ok(adminOpsService.approveSeller(currentUser.getUserId(), id));
    }

    @PostMapping("/sellers/{id}/reject")
    public ApiResponse<SellerProfileView> rejectSeller(@PathVariable UUID id,
                                                       @Valid @RequestBody RejectRequest request) {
        return ApiResponse.ok(adminOpsService.rejectSeller(currentUser.getUserId(), id, request.reason()));
    }

    @PostMapping("/sellers/{id}/suspend")
    public ApiResponse<SellerProfileView> suspendSeller(@PathVariable UUID id) {
        return ApiResponse.ok(adminOpsService.suspendSeller(currentUser.getUserId(), id));
    }

    @PostMapping("/sellers/{id}/reinstate")
    public ApiResponse<SellerProfileView> reinstateSeller(@PathVariable UUID id) {
        return ApiResponse.ok(adminOpsService.reinstateSeller(currentUser.getUserId(), id));
    }

    @GetMapping("/products")
    public ApiResponse<PageResponse<ProductView>> products(@RequestParam(required = false) String status,
                                                           @RequestParam(defaultValue = "0") int page,
                                                           @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(adminOpsService.productQueue(status, page, size));
    }

    @PostMapping("/products/{id}/approve")
    public ApiResponse<ProductView> approveProduct(@PathVariable UUID id) {
        return ApiResponse.ok(adminOpsService.approveProduct(currentUser.getUserId(), id));
    }

    @PostMapping("/products/{id}/reject")
    public ApiResponse<ProductView> rejectProduct(@PathVariable UUID id,
                                                  @Valid @RequestBody RejectRequest request) {
        return ApiResponse.ok(adminOpsService.rejectProduct(currentUser.getUserId(), id, request.reason()));
    }

    @PostMapping("/products/{id}/suspend")
    public ApiResponse<ProductView> suspendProduct(@PathVariable UUID id) {
        return ApiResponse.ok(adminOpsService.suspendProduct(currentUser.getUserId(), id));
    }

    @GetMapping("/orders")
    public ApiResponse<PageResponse<ParentOrderView>> orders(@RequestParam(defaultValue = "0") int page,
                                                             @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(adminOpsService.orders(page, size));
    }

    @PostMapping("/orders/{sellerOrderId}/resolve-dispute")
    public ApiResponse<SellerOrderView> resolveDispute(@PathVariable UUID sellerOrderId,
                                                       @Valid @RequestBody DisputeResolveRequest request) {
        return ApiResponse.ok(adminOpsService.resolveDispute(currentUser.getUserId(), sellerOrderId,
                request.resolution(), request.reason()));
    }
}
