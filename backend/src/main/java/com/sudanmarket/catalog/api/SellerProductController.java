package com.sudanmarket.catalog.api;

import com.sudanmarket.catalog.api.CatalogDtos.InventoryAdjustRequest;
import com.sudanmarket.catalog.api.CatalogDtos.ProductCreateRequest;
import com.sudanmarket.catalog.api.CatalogDtos.ProductUpdateRequest;
import com.sudanmarket.catalog.api.CatalogDtos.ProductView;
import com.sudanmarket.catalog.application.ProductService;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/seller")
@RequiredArgsConstructor
@PreAuthorize("hasRole('SELLER')")
public class SellerProductController {

    private final ProductService productService;
    private final CurrentUserService currentUser;

    @GetMapping("/products")
    public ApiResponse<PageResponse<ProductView>> products(@RequestParam(defaultValue = "0") int page,
                                                           @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(productService.sellerProducts(currentUser.getUserId(), page, size));
    }

    @PostMapping("/products")
    public ApiResponse<ProductView> create(@Valid @RequestBody ProductCreateRequest request) {
        return ApiResponse.ok(productService.create(currentUser.getUserId(), request));
    }

    @PutMapping("/products/{id}")
    public ApiResponse<ProductView> update(@PathVariable UUID id, @Valid @RequestBody ProductUpdateRequest request) {
        return ApiResponse.ok(productService.update(currentUser.getUserId(), id, request));
    }

    @PostMapping("/products/{id}/submit")
    public ApiResponse<ProductView> submit(@PathVariable UUID id) {
        return ApiResponse.ok(productService.submit(currentUser.getUserId(), id));
    }

    @PostMapping("/products/{id}/hide")
    public ApiResponse<ProductView> hide(@PathVariable UUID id) {
        return ApiResponse.ok(productService.hide(currentUser.getUserId(), id));
    }

    @PostMapping("/inventory/{productId}/adjust")
    public ApiResponse<ProductView> adjust(@PathVariable UUID productId,
                                           @Valid @RequestBody InventoryAdjustRequest request) {
        return ApiResponse.ok(productService.adjustInventory(currentUser.getUserId(), productId, request));
    }
}
