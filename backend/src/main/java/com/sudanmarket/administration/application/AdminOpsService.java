package com.sudanmarket.administration.application;

import com.sudanmarket.catalog.api.CatalogDtos.ProductView;
import com.sudanmarket.catalog.application.ProductMapper;
import com.sudanmarket.catalog.domain.Product;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.catalog.domain.ProductStatus;
import com.sudanmarket.commerce.api.CommerceDtos.ParentOrderView;
import com.sudanmarket.commerce.api.CommerceDtos.SellerOrderView;
import com.sudanmarket.commerce.application.OrderService;
import com.sudanmarket.sellers.api.SellerDtos.SellerProfileView;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.sellers.domain.SellerStatus;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AdminOpsService {

    private final SellerProfileRepository sellerRepository;
    private final ProductRepository productRepository;
    private final ProductMapper productMapper;
    private final OrderService orderService;
    private final AuditService auditService;

    public PageResponse<SellerProfileView> sellerQueue(String status, int page, int size) {
        PageRequest pageable = PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.ASC, "createdAt"));
        if (status == null || status.isBlank()) {
            return PageResponse.from(sellerRepository.findAll(pageable), SellerProfileView::from);
        }
        return PageResponse.from(sellerRepository.findByStatus(parseSellerStatus(status), pageable), SellerProfileView::from);
    }

    @Transactional
    public SellerProfileView approveSeller(UUID adminId, UUID sellerId) {
        SellerProfile seller = requireSeller(sellerId);
        if (seller.getStatus() != SellerStatus.PENDING_VERIFICATION && seller.getStatus() != SellerStatus.REGISTERED) {
            throw ApiException.conflict("SELLER_INVALID_STATE", "لا يمكن اعتماد البائع في حالته الحالية");
        }
        seller.setStatus(SellerStatus.APPROVED);
        seller.setReviewedBy(adminId);
        seller.setReviewedAt(Instant.now());
        seller.setRejectionReason(null);
        sellerRepository.save(seller);
        auditService.record(adminId, "SELLER_APPROVED", "SellerProfile", sellerId, null);
        return SellerProfileView.from(seller);
    }

    @Transactional
    public SellerProfileView rejectSeller(UUID adminId, UUID sellerId, String reason) {
        SellerProfile seller = requireSeller(sellerId);
        if (seller.getStatus() != SellerStatus.PENDING_VERIFICATION && seller.getStatus() != SellerStatus.REGISTERED) {
            throw ApiException.conflict("SELLER_INVALID_STATE", "لا يمكن رفض البائع في حالته الحالية");
        }
        seller.setStatus(SellerStatus.REJECTED);
        seller.setRejectionReason(reason);
        seller.setReviewedBy(adminId);
        seller.setReviewedAt(Instant.now());
        sellerRepository.save(seller);
        auditService.record(adminId, "SELLER_REJECTED", "SellerProfile", sellerId, reason);
        return SellerProfileView.from(seller);
    }

    @Transactional
    public SellerProfileView suspendSeller(UUID adminId, UUID sellerId) {
        SellerProfile seller = requireSeller(sellerId);
        if (seller.getStatus() != SellerStatus.APPROVED) {
            throw ApiException.conflict("SELLER_INVALID_STATE", "البائع غير معتمد");
        }
        seller.setStatus(SellerStatus.SUSPENDED);
        sellerRepository.save(seller);
        List<Product> products = productRepository.findBySellerId(sellerId);
        products.stream().filter(p -> p.getStatus() == ProductStatus.PUBLISHED).forEach(p -> {
            p.setStatus(ProductStatus.SUSPENDED);
            p.setModerationReason("تعليق حساب البائع");
            productRepository.save(p);
        });
        auditService.record(adminId, "SELLER_SUSPENDED", "SellerProfile", sellerId,
                "productsSuspended=" + products.size());
        return SellerProfileView.from(seller);
    }

    @Transactional
    public SellerProfileView reinstateSeller(UUID adminId, UUID sellerId) {
        SellerProfile seller = requireSeller(sellerId);
        if (seller.getStatus() != SellerStatus.SUSPENDED) {
            throw ApiException.conflict("SELLER_INVALID_STATE", "البائع غير موقوف");
        }
        seller.setStatus(SellerStatus.APPROVED);
        sellerRepository.save(seller);
        auditService.record(adminId, "SELLER_REINSTATED", "SellerProfile", sellerId, null);
        return SellerProfileView.from(seller);
    }

    public PageResponse<ProductView> productQueue(String status, int page, int size) {
        PageRequest pageable = PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.ASC, "createdAt"));
        if (status == null || status.isBlank()) {
            return PageResponse.from(productRepository.findAll(pageable), productMapper::toView);
        }
        ProductStatus productStatus;
        try {
            productStatus = ProductStatus.valueOf(status.toUpperCase());
        } catch (IllegalArgumentException e) {
            throw ApiException.validation("حالة منتج غير معروفة: " + status);
        }
        return PageResponse.from(productRepository.findByStatus(productStatus, pageable), productMapper::toView);
    }

    @Transactional
    public ProductView approveProduct(UUID adminId, UUID productId) {
        Product product = requireProduct(productId);
        if (product.getStatus() != ProductStatus.UNDER_REVIEW) {
            throw ApiException.conflict("PRODUCT_INVALID_STATE", "المنتج ليس قيد المراجعة");
        }
        product.setStatus(ProductStatus.PUBLISHED);
        product.setReviewedBy(adminId);
        product.setReviewedAt(Instant.now());
        product.setModerationReason(null);
        productRepository.save(product);
        auditService.record(adminId, "PRODUCT_APPROVED", "Product", productId, product.getName());
        return productMapper.toView(product);
    }

    @Transactional
    public ProductView rejectProduct(UUID adminId, UUID productId, String reason) {
        Product product = requireProduct(productId);
        if (product.getStatus() != ProductStatus.UNDER_REVIEW) {
            throw ApiException.conflict("PRODUCT_INVALID_STATE", "المنتج ليس قيد المراجعة");
        }
        product.setStatus(ProductStatus.REJECTED);
        product.setModerationReason(reason);
        product.setReviewedBy(adminId);
        product.setReviewedAt(Instant.now());
        productRepository.save(product);
        auditService.record(adminId, "PRODUCT_REJECTED", "Product", productId, reason);
        return productMapper.toView(product);
    }

    @Transactional
    public ProductView suspendProduct(UUID adminId, UUID productId) {
        Product product = requireProduct(productId);
        if (product.getStatus() != ProductStatus.PUBLISHED) {
            throw ApiException.conflict("PRODUCT_INVALID_STATE", "المنتج ليس منشوراً");
        }
        product.setStatus(ProductStatus.SUSPENDED);
        product.setModerationReason("تم التعليق من الإدارة");
        productRepository.save(product);
        auditService.record(adminId, "PRODUCT_SUSPENDED", "Product", productId, null);
        return productMapper.toView(product);
    }

    public PageResponse<ParentOrderView> orders(int page, int size) {
        return orderService.adminOrders(page, size);
    }

    @Transactional
    public SellerOrderView resolveDispute(UUID adminId, UUID sellerOrderId, String resolution, String reason) {
        return orderService.resolveDispute(adminId, sellerOrderId, resolution, reason);
    }

    private SellerProfile requireSeller(UUID id) {
        return sellerRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("SELLER_NOT_FOUND", "البائع غير موجود"));
    }

    private Product requireProduct(UUID id) {
        return productRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("PRODUCT_NOT_FOUND", "المنتج غير موجود"));
    }

    private SellerStatus parseSellerStatus(String status) {
        try {
            return SellerStatus.valueOf(status.toUpperCase());
        } catch (IllegalArgumentException e) {
            throw ApiException.validation("حالة بائع غير معروفة: " + status);
        }
    }
}
