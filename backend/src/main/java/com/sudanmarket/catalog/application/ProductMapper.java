package com.sudanmarket.catalog.application;

import com.sudanmarket.catalog.api.CatalogDtos.ProductView;
import com.sudanmarket.catalog.domain.CategoryRepository;
import com.sudanmarket.catalog.domain.Inventory;
import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.sellers.domain.StoreRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Component
@RequiredArgsConstructor
public class ProductMapper {

    private final StoreRepository storeRepository;
    private final CategoryRepository categoryRepository;
    private final InventoryRepository inventoryRepository;

    public ProductView toView(Product p) {
        return toViews(List.of(p)).getFirst();
    }

    public List<ProductView> toViews(List<Product> products) {
        if (products.isEmpty()) {
            return List.of();
        }
        List<UUID> productIds = products.stream().map(Product::getId).toList();
        Map<UUID, Inventory> inventories = inventoryRepository.findByProductIdIn(productIds).stream()
                .collect(Collectors.toMap(Inventory::getProductId, Function.identity()));
        Map<UUID, String> storeNames = storeRepository.findAllById(
                        products.stream().map(Product::getStoreId).distinct().toList()).stream()
                .collect(Collectors.toMap(s -> s.getId(), s -> s.getName()));
        Map<UUID, String> categoryNames = categoryRepository.findAllById(
                        products.stream().map(Product::getCategoryId).distinct().toList()).stream()
                .collect(Collectors.toMap(c -> c.getId(), c -> c.getNameAr()));
        return products.stream().map(p -> {
            Inventory inv = inventories.get(p.getId());
            return new ProductView(p.getId(), p.getStoreId(), storeNames.get(p.getStoreId()), p.getSellerId(),
                    p.getCategoryId(), categoryNames.get(p.getCategoryId()), p.getName(), p.getDescription(),
                    p.getUnit(), p.getPriceMinor(), p.getImageUrl(), p.getStatus(), p.getModerationReason(),
                    inv == null ? 0 : inv.available(), inv == null ? 0 : inv.getTotalQty(),
                    inv == null ? 0 : inv.getReservedQty(), p.getCreatedAt());
        }).toList();
    }
}
