package com.sudanmarket.identity.application;

import com.sudanmarket.identity.api.IdentityDtos.AuthResponse;
import com.sudanmarket.identity.api.IdentityDtos.LoginRequest;
import com.sudanmarket.identity.api.IdentityDtos.RegisterRequest;
import com.sudanmarket.identity.api.IdentityDtos.UserView;
import com.sudanmarket.identity.domain.AccountType;
import com.sudanmarket.identity.domain.Role;
import com.sudanmarket.identity.domain.User;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import com.sudanmarket.shared.security.JwtService;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class AuthService {

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final AuditService auditService;

    @Transactional
    public AuthResponse register(RegisterRequest request) {
        String email = request.email().trim().toLowerCase();
        if (userRepository.existsByEmail(email)) {
            throw ApiException.conflict("AUTH_EMAIL_EXISTS", "البريد الإلكتروني مسجل مسبقاً");
        }
        Role role = Role.BUYER;
        if (request.desiredRole() != null) {
            if (request.desiredRole() != Role.BUYER && request.desiredRole() != Role.SELLER) {
                throw ApiException.validation("الدور المطلوب يجب أن يكون BUYER أو SELLER");
            }
            role = request.desiredRole();
        }
        User user = new User();
        user.setFullName(request.fullName().trim());
        user.setEmail(email);
        user.setPhone(request.phone());
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setRole(role);
        user.setAccountType(request.accountType() == null ? AccountType.INDIVIDUAL : request.accountType());
        user.setBusinessName(request.businessName());
        user.setEnabled(true);
        userRepository.save(user);
        auditService.record(user.getId(), "AUTH_REGISTER", "User", user.getId(), "role=" + role);
        return buildAuth(user);
    }

    @Transactional
    public AuthResponse login(LoginRequest request) {
        String email = request.email().trim().toLowerCase();
        User user = userRepository.findByEmail(email).orElse(null);
        if (user == null || !passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            auditService.record(user == null ? null : user.getId(), "AUTH_LOGIN_FAILED", "User",
                    user == null ? null : user.getId(), "email=" + email);
            throw new ApiException("AUTH_INVALID_CREDENTIALS", org.springframework.http.HttpStatus.UNAUTHORIZED,
                    "البريد أو كلمة المرور غير صحيحة");
        }
        if (!user.isEnabled()) {
            throw new ApiException("AUTH_ACCOUNT_DISABLED", org.springframework.http.HttpStatus.FORBIDDEN,
                    "الحساب معطّل، تواصل مع الإدارة");
        }
        auditService.record(user.getId(), "AUTH_LOGIN", "User", user.getId(), null);
        return buildAuth(user);
    }

    private AuthResponse buildAuth(User user) {
        JwtService.IssuedToken token = jwtService.issue(user.getId(), user.getEmail(), user.getRole().name());
        return new AuthResponse(token.token(), "Bearer", token.expiresAt(), UserView.from(user));
    }
}
