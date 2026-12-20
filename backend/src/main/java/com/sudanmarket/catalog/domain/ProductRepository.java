package com.sudanmarket.catalog.domain;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.UUID;

public interface ProductRepository extends JpaRepository<Product, UUID> {

    @Query("""
            select p from Product p
            where p.status = :status
              and (:categoryId is null or p.categoryId = :categoryId)
              and (:q is null or lower(p.name) like lower(concat('%', cast(:q as string), '%')))
            """)
    Page<Product> searchPublic(@Param("status") ProductStatus status,
                               @Param("categoryId") UUID categoryId,
                               @Param("q") String q,
                               Pageable pageable);

    Page<Product> findBySellerIdOrderByCreatedAtDesc(UUID sellerId, Pageable pageable);

    List<Product> findBySellerId(UUID sellerId);

    List<Product> findByStoreIdAndStatus(UUID storeId, ProductStatus status);

    Page<Product> findByStatus(ProductStatus status, Pageable pageable);

    boolean existsByCategoryId(UUID categoryId);
}
