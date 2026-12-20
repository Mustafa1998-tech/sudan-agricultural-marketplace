package com.sudanmarket.sellers.domain;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SellerProfileRepository extends JpaRepository<SellerProfile, UUID> {

    Optional<SellerProfile> findByUserId(UUID userId);

    Page<SellerProfile> findByStatus(SellerStatus status, Pageable pageable);

    List<SellerProfile> findByStatus(SellerStatus status);
}
