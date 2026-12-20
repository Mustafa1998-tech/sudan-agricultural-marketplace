package com.sudanmarket.catalog.api;

import com.sudanmarket.catalog.api.CatalogDtos.CategoryView;
import com.sudanmarket.catalog.api.CatalogDtos.ProductView;
import com.sudanmarket.catalog.api.CatalogDtos.PublicSellerDetailView;
import com.sudanmarket.catalog.api.CatalogDtos.StoreDetailView;
import com.sudanmarket.catalog.application.CatalogQueryService;
import com.sudanmarket.sellers.api.SellerDtos.PublicStoreView;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.api.PageResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/public")
@RequiredArgsConstructor
public class PublicCatalogController {

    private final CatalogQueryService catalogQueryService;

    @GetMapping("/categories")
    public ApiResponse<List<CategoryView>> categories() {
        return ApiResponse.ok(catalogQueryService.categories());
    }

    @GetMapping("/products")
    public ApiResponse<PageResponse<ProductView>> products(@RequestParam(required = false) String q,
                                                           @RequestParam(required = false) UUID categoryId,
                                                           @RequestParam(defaultValue = "0") int page,
                                                           @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(catalogQueryService.products(q, categoryId, page, size));
    }

    @GetMapping("/products/{id}")
    public ApiResponse<ProductView> product(@PathVariable UUID id) {
        return ApiResponse.ok(catalogQueryService.product(id));
    }

    @GetMapping("/stores")
    public ApiResponse<List<PublicStoreView>> stores() {
        return ApiResponse.ok(catalogQueryService.stores());
    }

    @GetMapping("/stores/{id}")
    public ApiResponse<StoreDetailView> store(@PathVariable UUID id) {
        return ApiResponse.ok(catalogQueryService.store(id));
    }

    @GetMapping("/sellers/{id}")
    public ApiResponse<PublicSellerDetailView> seller(@PathVariable UUID id) {
        return ApiResponse.ok(catalogQueryService.seller(id));
    }
}
