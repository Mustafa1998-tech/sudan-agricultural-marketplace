package com.sudanmarket.catalog.application;

import com.sudanmarket.catalog.api.CatalogDtos.CategoryView;
import com.sudanmarket.catalog.api.CatalogDtos.ProductView;
import com.sudanmarket.catalog.api.CatalogDtos.PublicSellerDetailView;
import com.sudanmarket.catalog.api.CatalogDtos.StoreDetailView;
import com.sudanmarket.catalog.domain.CategoryRepository;
import com.sudanmarket.catalog.domain.InventoryRepository;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.catalog.domain.ProductStatus;
import com.sudanmarket.sellers.api.SellerDtos.PublicSellerView;
import com.sudanmarket.sellers.api.SellerDtos.PublicStoreView;
import com.sudanmarket.sellers.api.SellerDtos.StoreView;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.sellers.domain.SellerStatus;
import com.sudanmarket.sellers.domain.Store;
import com.sudanmarket.sellers.domain.StoreRepository;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.error.ApiException;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class CatalogQueryService {

    private final ProductRepository productRepository;
    private final CategoryRepository categoryRepository;
    private final StoreRepository storeRepository;
    private final SellerProfileRepository sellerRepository;
    private final InventoryRepository inventoryRepository;
    private final ProductMapper productMapper;

    public List<CategoryView> categories() {
        return categoryRepository.findByActiveTrueOrderBySortOrderAscNameArAsc().stream()
                .map(CategoryView::from).toList();
    }

    public PageResponse<ProductView> products(String q, UUID categoryId, int page, int size) {
        Page<Product> result = productRepository.searchPublic(ProductStatus.PUBLISHED, categoryId,
                q == null || q.isBlank() ? null : q.trim(),
                PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt")));
        return PageResponse.from(result, productMapper::toView);
    }

    public ProductView product(UUID id) {
        Product product = productRepository.findById(id)
                .filter(p -> p.getStatus() == ProductStatus.PUBLISHED)
                .orElseThrow(() -> ApiException.notFound("PRODUCT_NOT_FOUND", "المنتج غير موجود أو غير منشور"));
        return productMapper.toView(product);
    }

    public List<PublicStoreView> stores() {
        List<Store> stores = storeRepository.findAll();
        return stores.stream().map(s -> new PublicStoreView(StoreView.from(s), sellerName(s.getSellerId()))).toList();
    }

    public StoreDetailView store(UUID id) {
        Store store = storeRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("STORE_NOT_FOUND", "المتجر غير موجود"));
        List<ProductView> products = productMapper.toViews(
                productRepository.findByStoreIdAndStatus(store.getId(), ProductStatus.PUBLISHED));
        return new StoreDetailView(new PublicStoreView(StoreView.from(store), sellerName(store.getSellerId())), products);
    }

    public PublicSellerDetailView seller(UUID id) {
        SellerProfile profile = sellerRepository.findById(id)
                .filter(p -> p.getStatus() == SellerStatus.APPROVED)
                .orElseThrow(() -> ApiException.notFound("SELLER_NOT_FOUND", "البائع غير موجود"));
        StoreView storeView = storeRepository.findBySellerId(profile.getId()).map(StoreView::from).orElse(null);
        List<ProductView> products = storeView == null ? List.of()
                : productMapper.toViews(productRepository.findByStoreIdAndStatus(storeView.id(), ProductStatus.PUBLISHED));
        return new PublicSellerDetailView(
                new PublicSellerView(profile.getId(), profile.getBusinessName(), profile.getDescription(),
                        profile.getCity(), storeView),
                products);
    }

    private String sellerName(UUID sellerId) {
        return sellerRepository.findById(sellerId).map(SellerProfile::getBusinessName).orElse("بائع");
    }
}
