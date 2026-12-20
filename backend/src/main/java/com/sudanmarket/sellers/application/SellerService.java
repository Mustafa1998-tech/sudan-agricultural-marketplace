package com.sudanmarket.sellers.application;

import com.sudanmarket.identity.domain.User;
import com.sudanmarket.identity.domain.UserRepository;
import com.sudanmarket.sellers.api.SellerDtos.FarmRequest;
import com.sudanmarket.sellers.api.SellerDtos.FarmView;
import com.sudanmarket.sellers.api.SellerDtos.OnboardingRequest;
import com.sudanmarket.sellers.api.SellerDtos.SellerProfileView;
import com.sudanmarket.sellers.api.SellerDtos.StoreRequest;
import com.sudanmarket.sellers.api.SellerDtos.StoreView;
import com.sudanmarket.sellers.domain.Farm;
import com.sudanmarket.sellers.domain.FarmRepository;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerProfileRepository;
import com.sudanmarket.sellers.domain.SellerStatus;
import com.sudanmarket.sellers.domain.Store;
import com.sudanmarket.sellers.domain.StoreRepository;
import com.sudanmarket.shared.audit.AuditService;
import com.sudanmarket.shared.error.ApiException;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SellerService {

    private final SellerProfileRepository sellerRepository;
    private final FarmRepository farmRepository;
    private final StoreRepository storeRepository;
    private final UserRepository userRepository;
    private final AuditService auditService;

    public SellerProfile requireProfile(UUID userId) {
        return sellerRepository.findByUserId(userId)
                .orElseThrow(() -> ApiException.notFound("SELLER_NOT_FOUND", "لا يوجد ملف بائع لهذا الحساب"));
    }

    public SellerProfileView profile(UUID userId) {
        return SellerProfileView.from(requireProfile(userId));
    }

    @Transactional
    public SellerProfileView onboard(UUID userId, OnboardingRequest request) {
        SellerProfile profile = sellerRepository.findByUserId(userId).orElseGet(() -> {
            SellerProfile p = new SellerProfile();
            p.setUserId(userId);
            p.setStatus(SellerStatus.REGISTERED);
            return p;
        });
        if (profile.getStatus() == SellerStatus.SUSPENDED) {
            throw ApiException.forbidden("حساب البائع موقوف، تواصل مع الإدارة");
        }
        profile.setBusinessName(request.businessName().trim());
        profile.setDescription(request.description());
        profile.setCity(request.city());
        profile.setContactPhone(request.contactPhone());
        profile.setDocumentsNote(request.documentsNote());
        profile.setRejectionReason(null);
        if (profile.getStatus() != SellerStatus.APPROVED) {
            profile.setStatus(SellerStatus.PENDING_VERIFICATION);
        }
        sellerRepository.save(profile);
        auditService.record(userId, "SELLER_ONBOARDING_SUBMITTED", "SellerProfile", profile.getId(),
                "status=" + profile.getStatus());
        return SellerProfileView.from(profile);
    }

    public List<FarmView> farms(UUID userId) {
        SellerProfile profile = requireProfile(userId);
        return farmRepository.findBySellerIdOrderByCreatedAtAsc(profile.getId()).stream().map(FarmView::from).toList();
    }

    @Transactional
    public FarmView addFarm(UUID userId, FarmRequest request) {
        SellerProfile profile = requireProfile(userId);
        if (profile.getStatus() == SellerStatus.SUSPENDED) {
            throw ApiException.forbidden("حساب البائع موقوف");
        }
        Farm farm = new Farm();
        farm.setSellerId(profile.getId());
        farm.setName(request.name().trim());
        farm.setCity(request.city());
        farm.setLatitude(request.latitude());
        farm.setLongitude(request.longitude());
        farm.setSizeNote(request.sizeNote());
        farm.setDescription(request.description());
        farmRepository.save(farm);
        auditService.record(userId, "FARM_CREATED", "Farm", farm.getId(), farm.getName());
        return FarmView.from(farm);
    }

    public StoreView store(UUID userId) {
        SellerProfile profile = requireProfile(userId);
        return storeRepository.findBySellerId(profile.getId()).map(StoreView::from)
                .orElseThrow(() -> ApiException.notFound("STORE_NOT_FOUND", "لم يتم إنشاء متجر بعد"));
    }

    @Transactional
    public StoreView createOrUpdateStore(UUID userId, StoreRequest request) {
        SellerProfile profile = requireProfile(userId);
        if (profile.getStatus() == SellerStatus.SUSPENDED) {
            throw ApiException.forbidden("حساب البائع موقوف");
        }
        Store store = storeRepository.findBySellerId(profile.getId()).orElseGet(() -> {
            Store s = new Store();
            s.setSellerId(profile.getId());
            s.setSlug(uniqueSlug(request.name()));
            return s;
        });
        store.setName(request.name().trim());
        store.setDescription(request.description());
        store.setCity(request.city());
        store.setLatitude(request.latitude());
        store.setLongitude(request.longitude());
        store.setLogoUrl(request.logoUrl());
        storeRepository.save(store);
        auditService.record(userId, "STORE_UPSERTED", "Store", store.getId(), store.getName());
        return StoreView.from(store);
    }

    public User user(UUID userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("USER_NOT_FOUND", "المستخدم غير موجود"));
    }

    private String uniqueSlug(String name) {
        String base = name.toLowerCase()
                .replaceAll("[^a-z0-9\\s-]", "")
                .trim().replaceAll("\\s+", "-");
        if (base.isBlank()) {
            base = "store";
        }
        String slug = base;
        int i = 1;
        while (storeRepository.existsBySlug(slug)) {
            slug = base + "-" + i++;
        }
        return slug;
    }
}
