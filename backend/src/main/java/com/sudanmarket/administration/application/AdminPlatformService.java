package com.sudanmarket.administration.application;

import com.sudanmarket.catalog.api.CatalogDtos.CategoryRequest;
import com.sudanmarket.catalog.api.CatalogDtos.CategoryView;
import com.sudanmarket.catalog.domain.Category;
import com.sudanmarket.catalog.domain.CategoryRepository;
import com.sudanmarket.catalog.domain.ProductRepository;
import com.sudanmarket.commerce.api.CommerceDtos.AdminUserView;
import com.sudanmarket.commerce.api.CommerceDtos.AuditLogView;
import com.sudanmarket.identity.domain.Role;
import com.sudanmarket.identity.domain.User;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.audit.AuditLog;
import com.sudanmarket.shared.audit.AuditLogRepository;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import com.sudanmarket.shared.settings.PlatformSettingsService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AdminPlatformService {

    private final UserRepository userRepository;
    private final CategoryRepository categoryRepository;
    private final ProductRepository productRepository;
    private final PlatformSettingsService settings;
    private final AuditLogRepository auditLogRepository;
    private final AuditService auditService;

    public PageResponse<AdminUserView> users(int page, int size) {
        return PageResponse.from(userRepository.findAll(
                PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt"))), this::toUserView);
    }

    @Transactional
    public AdminUserView updateRole(UUID adminId, UUID userId, String role) {
        if (adminId.equals(userId)) {
            throw ApiException.conflict("ADMIN_SELF_ACTION", "لا يمكنك تغيير دورك بنفسك");
        }
        User user = requireUser(userId);
        Role newRole;
        try {
            newRole = Role.valueOf(role.toUpperCase());
        } catch (IllegalArgumentException e) {
            throw ApiException.validation("دور غير معروف: " + role);
        }
        user.setRole(newRole);
        userRepository.save(user);
        auditService.record(adminId, "USER_ROLE_UPDATED", "User", userId, "role=" + newRole);
        return toUserView(user);
    }

    @Transactional
    public AdminUserView setEnabled(UUID adminId, UUID userId, boolean enabled) {
        if (adminId.equals(userId)) {
            throw ApiException.conflict("ADMIN_SELF_ACTION", "لا يمكنك تعطيل حسابك بنفسك");
        }
        User user = requireUser(userId);
        user.setEnabled(enabled);
        userRepository.save(user);
        auditService.record(adminId, enabled ? "USER_ENABLED" : "USER_DISABLED", "User", userId, null);
        return toUserView(user);
    }

    public List<CategoryView> categories() {
        return categoryRepository.findAll(Sort.by(Sort.Direction.ASC, "sortOrder")).stream()
                .map(CategoryView::from).toList();
    }

    @Transactional
    public CategoryView createCategory(UUID adminId, CategoryRequest request) {
        Category category = new Category();
        apply(category, request);
        category.setSlug(uniqueSlug(request));
        categoryRepository.save(category);
        auditService.record(adminId, "CATEGORY_CREATED", "Category", category.getId(), category.getNameAr());
        return CategoryView.from(category);
    }

    @Transactional
    public CategoryView updateCategory(UUID adminId, UUID id, CategoryRequest request) {
        Category category = categoryRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("CATEGORY_NOT_FOUND", "الفئة غير موجودة"));
        apply(category, request);
        if (request.slug() != null && !request.slug().isBlank() && !request.slug().equals(category.getSlug())) {
            if (categoryRepository.existsBySlug(request.slug())) {
                throw ApiException.conflict("CATEGORY_SLUG_EXISTS", "الرابط مستخدم مسبقاً");
            }
            category.setSlug(request.slug().trim());
        }
        categoryRepository.save(category);
        auditService.record(adminId, "CATEGORY_UPDATED", "Category", id, category.getNameAr());
        return CategoryView.from(category);
    }

    @Transactional
    public void deleteCategory(UUID adminId, UUID id) {
        Category category = categoryRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("CATEGORY_NOT_FOUND", "الفئة غير موجودة"));
        if (productRepository.existsByCategoryId(id)) {
            throw ApiException.conflict("CATEGORY_IN_USE", "لا يمكن حذف فئة تحتوي منتجات");
        }
        categoryRepository.delete(category);
        auditService.record(adminId, "CATEGORY_DELETED", "Category", id, category.getNameAr());
    }

    public Map<String, String> settings() {
        return settings.all();
    }

    @Transactional
    public Map<String, String> updateSettings(UUID adminId, Map<String, String> values) {
        try {
            settings.update(values);
        } catch (IllegalArgumentException e) {
            throw ApiException.validation(e.getMessage());
        }
        auditService.record(adminId, "SETTINGS_UPDATED", "PlatformSetting", null, values.toString());
        return settings.all();
    }

    public PageResponse<AuditLogView> auditLogs(int page, int size) {
        return PageResponse.from(auditLogRepository.findAll(
                PageRequest.of(page, Math.min(size, 100), Sort.by(Sort.Direction.DESC, "createdAt"))),
                this::toAuditView);
    }

    private void apply(Category category, CategoryRequest request) {
        category.setNameAr(request.nameAr().trim());
        category.setNameEn(request.nameEn());
        category.setSortOrder(request.sortOrder() == null ? 0 : request.sortOrder());
        category.setActive(request.active() == null || request.active());
        category.setParentId(request.parentId());
    }

    private String uniqueSlug(CategoryRequest request) {
        String base;
        if (request.slug() != null && !request.slug().isBlank()) {
            base = request.slug().trim().toLowerCase().replaceAll("[^a-z0-9-]", "-");
        } else if (request.nameEn() != null && !request.nameEn().isBlank()) {
            base = request.nameEn().trim().toLowerCase().replaceAll("[^a-z0-9\\s-]", "").replaceAll("\\s+", "-");
        } else {
            base = "cat";
        }
        if (base.isBlank()) {
            base = "cat";
        }
        String slug = base;
        int i = 1;
        while (categoryRepository.existsBySlug(slug)) {
            slug = base + "-" + i++;
        }
        return slug;
    }

    private User requireUser(UUID id) {
        return userRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("USER_NOT_FOUND", "المستخدم غير موجود"));
    }

    private AdminUserView toUserView(User u) {
        return new AdminUserView(u.getId(), u.getFullName(), u.getEmail(), u.getPhone(), u.getRole().name(),
                u.getAccountType().name(), u.getBusinessName(), u.isEnabled(), u.getCreatedAt());
    }

    private AuditLogView toAuditView(AuditLog a) {
        return new AuditLogView(a.getId(), a.getActorUserId(), a.getAction(), a.getEntityType(),
                a.getEntityId(), a.getDetails(), a.getIpAddress(), a.getCreatedAt());
    }
}
