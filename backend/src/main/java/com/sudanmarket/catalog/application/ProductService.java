package com.sudanmarket.catalog.application;

import com.sudanmarket.catalog.api.CatalogDtos.InventoryAdjustRequest;
import com.sudanmarket.catalog.api.CatalogDtos.ProductCreateRequest;
import com.sudanmarket.catalog.api.CatalogDtos.ProductUpdateRequest;
import com.sudanmarket.catalog.api.CatalogDtos.ProductView;
import com.sudanmarket.catalog.domain.CategoryRepository;
import com.sudanmarket.catalog.domain.Inventory;
import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.catalog.domain.ProductStatus;
import com.sudanmarket.catalog.domain.StockAdjustment;
import com.sudanmarket.catalog.domain.StockAdjustmentRepository;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerStatus;
import com.sudanmarket.sellers.domain.Store;
import com.sudanmarket.sellers.domain.StoreRepository;
import com.sudanmarket.sellers.application.SellerService;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Objects;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class ProductService {

    private final ProductRepository productRepository;
    private final InventoryRepository inventoryRepository;
    private final StockAdjustmentRepository stockAdjustmentRepository;
    private final CategoryRepository categoryRepository;
    private final StoreRepository storeRepository;
    private final SellerService sellerService;
    private final ProductMapper productMapper;
    private final AuditService auditService;

    public PageResponse<ProductView> sellerProducts(UUID userId, int page, int size) {
        SellerProfile profile = sellerService.requireProfile(userId);
        Page<Product> products = productRepository.findBySellerIdOrderByCreatedAtDesc(profile.getId(),
                PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt")));
        return PageResponse.from(products, productMapper::toView);
    }

    @Transactional
    public ProductView create(UUID userId, ProductCreateRequest request) {
        SellerProfile profile = sellerService.requireProfile(userId);
        if (profile.getStatus() == SellerStatus.SUSPENDED) {
            throw ApiException.forbidden("حساب البائع موقوف");
        }
        Store store = storeRepository.findBySellerId(profile.getId())
                .orElseThrow(() -> ApiException.conflict("STORE_REQUIRED", "أنشئ متجراً أولاً"));
        categoryRepository.findById(request.categoryId())
                .orElseThrow(() -> ApiException.notFound("CATEGORY_NOT_FOUND", "الفئة غير موجودة"));
        Product product = new Product();
        product.setStoreId(store.getId());
        product.setSellerId(profile.getId());
        product.setCategoryId(request.categoryId());
        product.setName(request.name().trim());
        product.setDescription(request.description());
        product.setUnit(request.unit());
        product.setPriceMinor(request.priceMinor());
        product.setImageUrl(request.imageUrl());
        product.setStatus(ProductStatus.DRAFT);
        productRepository.save(product);

        Inventory inventory = new Inventory();
        inventory.setProductId(product.getId());
        inventory.setTotalQty(request.initialStock());
        inventoryRepository.save(inventory);

        auditService.record(userId, "PRODUCT_CREATED", "Product", product.getId(), product.getName());
        return productMapper.toView(product);
    }

    @Transactional
    public ProductView update(UUID userId, UUID productId, ProductUpdateRequest request) {
        SellerProfile profile = sellerService.requireProfile(userId);
        Product product = ownProduct(profile, productId);
        boolean coreChanged = false;
        if (request.name() != null && !request.name().isBlank() && !request.name().trim().equals(product.getName())) {
            product.setName(request.name().trim());
            coreChanged = true;
        }
        if (request.description() != null) {
            product.setDescription(request.description());
        }
        if (request.categoryId() != null && !request.categoryId().equals(product.getCategoryId())) {
            categoryRepository.findById(request.categoryId())
                    .orElseThrow(() -> ApiException.notFound("CATEGORY_NOT_FOUND", "الفئة غير موجودة"));
            product.setCategoryId(request.categoryId());
            coreChanged = true;
        }
        if (request.unit() != null && request.unit() != product.getUnit()) {
            product.setUnit(request.unit());
            coreChanged = true;
        }
        if (request.priceMinor() != null && request.priceMinor() > 0 && request.priceMinor() != product.getPriceMinor()) {
            product.setPriceMinor(request.priceMinor());
            coreChanged = true;
        }
        if (request.imageUrl() != null) {
            product.setImageUrl(request.imageUrl());
        }
        if (coreChanged && product.getStatus() == ProductStatus.PUBLISHED) {
            product.setStatus(ProductStatus.UNDER_REVIEW);
            product.setModerationReason("إعادة مراجعة بعد تعديل بيانات رئيسية");
        }
        productRepository.save(product);
        auditService.record(userId, "PRODUCT_UPDATED", "Product", product.getId(), "coreChanged=" + coreChanged);
        return productMapper.toView(product);
    }

    @Transactional
    public ProductView submit(UUID userId, UUID productId) {
        SellerProfile profile = sellerService.requireProfile(userId);
        if (profile.getStatus() != SellerStatus.APPROVED) {
            throw ApiException.forbidden("يجب اعتماد حساب البائع قبل نشر المنتجات");
        }
        Product product = ownProduct(profile, productId);
        if (product.getStatus() != ProductStatus.DRAFT && product.getStatus() != ProductStatus.REJECTED) {
            throw ApiException.conflict("PRODUCT_INVALID_STATE", "لا يمكن إرسال المنتج للمراجعة في حالته الحالية");
        }
        product.setStatus(ProductStatus.UNDER_REVIEW);
        product.setModerationReason(null);
        productRepository.save(product);
        auditService.record(userId, "PRODUCT_SUBMITTED", "Product", product.getId(), null);
        return productMapper.toView(product);
    }

    @Transactional
    public ProductView hide(UUID userId, UUID productId) {
        SellerProfile profile = sellerService.requireProfile(userId);
        Product product = ownProduct(profile, productId);
        if (product.getStatus() != ProductStatus.PUBLISHED) {
            throw ApiException.conflict("PRODUCT_INVALID_STATE", "المنتج ليس منشوراً");
        }
        product.setStatus(ProductStatus.DRAFT);
        productRepository.save(product);
        auditService.record(userId, "PRODUCT_HIDDEN", "Product", product.getId(), null);
        return productMapper.toView(product);
    }

    @Transactional
    public ProductView adjustInventory(UUID userId, UUID productId, InventoryAdjustRequest request) {
        SellerProfile profile = sellerService.requireProfile(userId);
        ownProduct(profile, productId);
        Inventory inventory = inventoryRepository.lockByProductId(productId)
                .orElseThrow(() -> ApiException.notFound("INVENTORY_NOT_FOUND", "لا يوجد سجل مخزون"));
        long newTotal = inventory.getTotalQty() + request.delta();
        if (newTotal < 0 || newTotal < inventory.getReservedQty() + inventory.getSoldQty()) {
            throw ApiException.conflict("INVENTORY_ADJUSTMENT_INVALID",
                    "الكمية الجديدة أقل من المحجوز والمباع أو سالبة");
        }
        inventory.setTotalQty(newTotal);
        inventoryRepository.save(inventory);

        StockAdjustment adjustment = new StockAdjustment();
        adjustment.setProductId(productId);
        adjustment.setDeltaQty(request.delta());
        adjustment.setReason(request.reason().trim());
        adjustment.setAdjustedBy(userId);
        stockAdjustmentRepository.save(adjustment);

        auditService.record(userId, "INVENTORY_ADJUSTED", "Inventory", inventory.getId(),
                "delta=" + request.delta() + ", reason=" + request.reason());
        Product product = productRepository.findById(productId)
                .orElseThrow(() -> ApiException.notFound("PRODUCT_NOT_FOUND", "المنتج غير موجود"));
        return productMapper.toView(product);
    }

    private Product ownProduct(SellerProfile profile, UUID productId) {
        Product product = productRepository.findById(productId)
                .orElseThrow(() -> ApiException.notFound("PRODUCT_NOT_FOUND", "المنتج غير موجود"));
        if (!Objects.equals(product.getSellerId(), profile.getId())) {
            throw ApiException.notOwner();
        }
        return product;
    }
}
