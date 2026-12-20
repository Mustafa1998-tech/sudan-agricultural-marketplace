package com.sudanmarket.sellers.domain;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface FarmRepository extends JpaRepository<Farm, UUID> {

    List<Farm> findBySellerIdOrderByCreatedAtAsc(UUID sellerId);
}
