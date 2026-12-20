package com.sudanmarket.administration.api;

import com.sudanmarket.administration.application.AdminPlatformService;
import com.sudanmarket.catalog.api.CatalogDtos.CategoryRequest;
import com.sudanmarket.catalog.api.CatalogDtos.CategoryView;
import com.sudanmarket.commerce.api.CommerceDtos.AdminUserView;
import com.sudanmarket.commerce.api.CommerceDtos.AuditLogView;
import com.sudanmarket.commerce.api.CommerceDtos.EnabledUpdateRequest;
import com.sudanmarket.commerce.api.CommerceDtos.RoleUpdateRequest;
import com.sudanmarket.commerce.api.CommerceDtos.SettingsUpdateRequest;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/admin")
@RequiredArgsConstructor
@PreAuthorize("hasRole('PLATFORM_ADMIN')")
public class AdminPlatformController {

    private final AdminPlatformService adminPlatformService;
    private final CurrentUserService currentUser;

    @GetMapping("/users")
    public ApiResponse<PageResponse<AdminUserView>> users(@RequestParam(defaultValue = "0") int page,
                                                          @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(adminPlatformService.users(page, size));
    }

    @PutMapping("/users/{id}/role")
    public ApiResponse<AdminUserView> updateRole(@PathVariable UUID id, @Valid @RequestBody RoleUpdateRequest request) {
        return ApiResponse.ok(adminPlatformService.updateRole(currentUser.getUserId(), id, request.role()));
    }

    @PutMapping("/users/{id}/enabled")
    public ApiResponse<AdminUserView> setEnabled(@PathVariable UUID id,
                                                 @Valid @RequestBody EnabledUpdateRequest request) {
        return ApiResponse.ok(adminPlatformService.setEnabled(currentUser.getUserId(), id, request.enabled()));
    }

    @GetMapping("/categories")
    public ApiResponse<List<CategoryView>> categories() {
        return ApiResponse.ok(adminPlatformService.categories());
    }

    @PostMapping("/categories")
    public ApiResponse<CategoryView> createCategory(@Valid @RequestBody CategoryRequest request) {
        return ApiResponse.ok(adminPlatformService.createCategory(currentUser.getUserId(), request));
    }

    @PutMapping("/categories/{id}")
    public ApiResponse<CategoryView> updateCategory(@PathVariable UUID id,
                                                    @Valid @RequestBody CategoryRequest request) {
        return ApiResponse.ok(adminPlatformService.updateCategory(currentUser.getUserId(), id, request));
    }

    @DeleteMapping("/categories/{id}")
    public ApiResponse<Void> deleteCategory(@PathVariable UUID id) {
        adminPlatformService.deleteCategory(currentUser.getUserId(), id);
        return ApiResponse.ok(null);
    }

    @GetMapping("/settings")
    public ApiResponse<Map<String, String>> settings() {
        return ApiResponse.ok(adminPlatformService.settings());
    }

    @PutMapping("/settings")
    public ApiResponse<Map<String, String>> updateSettings(@Valid @RequestBody SettingsUpdateRequest request) {
        return ApiResponse.ok(adminPlatformService.updateSettings(currentUser.getUserId(), request.values()));
    }

    @GetMapping("/audit-logs")
    public ApiResponse<PageResponse<AuditLogView>> auditLogs(@RequestParam(defaultValue = "0") int page,
                                                             @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(adminPlatformService.auditLogs(page, size));
    }
}
