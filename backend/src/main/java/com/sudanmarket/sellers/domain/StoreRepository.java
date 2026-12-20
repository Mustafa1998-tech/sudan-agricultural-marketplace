package com.sudanmarket.sellers.domain;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface StoreRepository extends JpaRepository<Store, UUID> {

    Optional<Store> findBySellerId(UUID sellerId);

    Optional<Store> findBySlug(String slug);

    boolean existsBySlug(String slug);
}
