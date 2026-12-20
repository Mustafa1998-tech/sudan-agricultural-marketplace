package com.sudanmarket.catalog.api;

import com.sudanmarket.catalog.domain.Category;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.catalog.domain.ProductStatus;
import com.sudanmarket.catalog.domain.Unit;
import com.sudanmarket.sellers.api.SellerDtos.PublicStoreView;
import com.sudanmarket.sellers.api.SellerDtos.PublicSellerView;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class CatalogDtos {

    private CatalogDtos() {
    }

    public record CategoryView(UUID id, UUID parentId, String nameAr, String nameEn, String slug,
                               int sortOrder, boolean active) {
        public static CategoryView from(Category c) {
            return new CategoryView(c.getId(), c.getParentId(), c.getNameAr(), c.getNameEn(), c.getSlug(),
                    c.getSortOrder(), c.isActive());
        }
    }

    public record CategoryRequest(@NotBlank(message = "الاسم العربي مطلوب") String nameAr, String nameEn,
                                  String slug, Integer sortOrder, Boolean active, UUID parentId) {
    }

    public record ProductView(UUID id, UUID storeId, String storeName, UUID sellerId, UUID categoryId,
                              String categoryName, String name, String description, Unit unit,
                              long priceMinor, String imageUrl, ProductStatus status, String moderationReason,
                              long availableQty, long totalQty, long reservedQty, Instant createdAt) {
    }

    public record ProductCreateRequest(
            @NotNull(message = "الفئة مطلوبة") UUID categoryId,
            @NotBlank(message = "اسم المنتج مطلوب") String name,
            String description,
            @NotNull(message = "الوحدة مطلوبة") Unit unit,
            @Min(value = 1, message = "السعر يجب أن يكون أكبر من صفر") long priceMinor,
            String imageUrl,
            @Min(value = 0, message = "الكمية لا تكون سالبة") long initialStock) {
    }

    public record ProductUpdateRequest(String name, String description, UUID categoryId, Unit unit,
                                       Long priceMinor, String imageUrl) {
    }

    public record InventoryAdjustRequest(@NotNull Long delta, @NotBlank(message = "السبب مطلوب") String reason) {
    }

    public record StoreDetailView(PublicStoreView store, List<ProductView> products) {
    }

    public record PublicSellerDetailView(PublicSellerView seller, List<ProductView> products) {
    }
}
