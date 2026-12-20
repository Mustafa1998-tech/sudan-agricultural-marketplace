package com.sudanmarket.identity.api;

import com.sudanmarket.identity.domain.AccountType;
import com.sudanmarket.identity.domain.Role;
import com.sudanmarket.identity.domain.User;
import com.sudanmarket.identity.domain.UserAddress;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.util.UUID;

public final class IdentityDtos {

    private IdentityDtos() {
    }

    public record RegisterRequest(
            @NotBlank(message = "الاسم مطلوب") String fullName,
            @NotBlank(message = "البريد مطلوب") @Email(message = "بريد غير صالح") String email,
            String phone,
            @NotBlank(message = "كلمة المرور مطلوبة") @Size(min = 8, message = "كلمة المرور 8 أحرف على الأقل") String password,
            AccountType accountType,
            String businessName,
            Role desiredRole) {
    }

    public record LoginRequest(
            @NotBlank @Email String email,
            @NotBlank String password) {
    }

    public record AuthResponse(String accessToken, String tokenType, Instant expiresAt, UserView user) {
    }

    public record UserView(UUID id, String fullName, String email, String phone, Role role,
                           AccountType accountType, String businessName, boolean enabled) {
        public static UserView from(User u) {
            return new UserView(u.getId(), u.getFullName(), u.getEmail(), u.getPhone(), u.getRole(),
                    u.getAccountType(), u.getBusinessName(), u.isEnabled());
        }
    }

    public record UpdateProfileRequest(String fullName, String phone, String businessName) {
    }

    public record AddressRequest(String label,
                                 @NotBlank(message = "المدينة مطلوبة") String city,
                                 @NotBlank(message = "العنوان مطلوب") String addressLine,
                                 String phone,
                                 Boolean isDefault) {
    }

    public record AddressView(UUID id, String label, String city, String addressLine, String phone, boolean isDefault) {
        public static AddressView from(UserAddress a) {
            return new AddressView(a.getId(), a.getLabel(), a.getCity(), a.getAddressLine(), a.getPhone(), a.isDefault());
        }
    }
}
