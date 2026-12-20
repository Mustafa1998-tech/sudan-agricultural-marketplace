package com.sudanmarket.identity.domain;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserAddressRepository extends JpaRepository<UserAddress, UUID> {

    List<UserAddress> findByUserIdOrderByIsDefaultDescCreatedAtAsc(UUID userId);

    Optional<UserAddress> findByIdAndUserId(UUID id, UUID userId);
}
