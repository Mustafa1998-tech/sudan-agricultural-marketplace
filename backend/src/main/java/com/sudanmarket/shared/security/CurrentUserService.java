package com.sudanmarket.shared.security;

import com.sudanmarket.shared.error.ApiException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;

import java.util.UUID;

@Service
public class CurrentUserService {

    public UUID getUserId() {
        return UUID.fromString(jwt().getSubject());
    }

    public String getRole() {
        String role = jwt().getClaimAsString("role");
        return role == null ? "" : role;
    }

    public String getEmail() {
        return jwt().getClaimAsString("email");
    }

    public boolean hasRole(String role) {
        return role.equals(getRole());
    }

    private Jwt jwt() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !(auth.getPrincipal() instanceof Jwt jwt)) {
            throw ApiException.unauthorized();
        }
        return jwt;
    }
}
