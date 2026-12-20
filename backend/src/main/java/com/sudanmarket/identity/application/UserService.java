package com.sudanmarket.identity.application;

import com.sudanmarket.identity.api.IdentityDtos.AddressRequest;
import com.sudanmarket.identity.api.IdentityDtos.AddressView;
import com.sudanmarket.identity.api.IdentityDtos.UpdateProfileRequest;
import com.sudanmarket.identity.api.IdentityDtos.UserView;
import com.sudanmarket.identity.domain.User;
import com.sudanmarket.identity.domain.UserAddress;
import com.sudanmarket.identity.domain.UserAddressRepository;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.shared.error.ApiException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class UserService {

    private final UserRepository userRepository;
    private final UserAddressRepository addressRepository;

    public User getOrThrow(UUID id) {
        return userRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("USER_NOT_FOUND", "المستخدم غير موجود"));
    }

    public UserView me(UUID userId) {
        return UserView.from(getOrThrow(userId));
    }

    @Transactional
    public UserView updateProfile(UUID userId, UpdateProfileRequest request) {
        User user = getOrThrow(userId);
        if (request.fullName() != null && !request.fullName().isBlank()) {
            user.setFullName(request.fullName().trim());
        }
        if (request.phone() != null) {
            user.setPhone(request.phone());
        }
        if (request.businessName() != null) {
            user.setBusinessName(request.businessName());
        }
        return UserView.from(userRepository.save(user));
    }

    public List<AddressView> addresses(UUID userId) {
        return addressRepository.findByUserIdOrderByIsDefaultDescCreatedAtAsc(userId).stream()
                .map(AddressView::from).toList();
    }

    @Transactional
    public AddressView addAddress(UUID userId, AddressRequest request) {
        UserAddress address = new UserAddress();
        address.setUserId(userId);
        apply(address, request);
        if (request.isDefault() != null && request.isDefault()) {
            clearDefaults(userId);
        }
        return AddressView.from(addressRepository.save(address));
    }

    @Transactional
    public AddressView updateAddress(UUID userId, UUID addressId, AddressRequest request) {
        UserAddress address = addressRepository.findByIdAndUserId(addressId, userId)
                .orElseThrow(() -> ApiException.notOwner());
        apply(address, request);
        if (request.isDefault() != null && request.isDefault()) {
            clearDefaults(userId);
            address.setDefault(true);
        }
        return AddressView.from(addressRepository.save(address));
    }

    @Transactional
    public void deleteAddress(UUID userId, UUID addressId) {
        UserAddress address = addressRepository.findByIdAndUserId(addressId, userId)
                .orElseThrow(() -> ApiException.notOwner());
        addressRepository.delete(address);
    }

    private void apply(UserAddress address, AddressRequest request) {
        address.setLabel(request.label());
        address.setCity(request.city().trim());
        address.setAddressLine(request.addressLine().trim());
        address.setPhone(request.phone());
        if (request.isDefault() != null) {
            address.setDefault(request.isDefault());
        }
    }

    private void clearDefaults(UUID userId) {
        List<UserAddress> existing = addressRepository.findByUserIdOrderByIsDefaultDescCreatedAtAsc(userId);
        existing.forEach(a -> a.setDefault(false));
        addressRepository.saveAll(existing);
    }
}
