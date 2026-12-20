package com.sudanmarket.sellers.api;

import com.sudanmarket.sellers.domain.Farm;
import com.sudanmarket.sellers.domain.SellerProfile;
import com.sudanmarket.sellers.domain.SellerStatus;
import com.sudanmarket.sellers.domain.Store;
import jakarta.validation.constraints.NotBlank;

import java.time.Instant;
import java.util.UUID;

public final class SellerDtos {

    private SellerDtos() {
    }

    public record OnboardingRequest(
            @NotBlank(message = "اسم النشاط مطلوب") String businessName,
            String description,
            String city,
            String contactPhone,
            String documentsNote) {
    }

    public record SellerProfileView(UUID id, UUID userId, String businessName, String description, String city,
                                    String contactPhone, SellerStatus status, String documentsNote,
                                    String rejectionReason, Instant createdAt) {
        public static SellerProfileView from(SellerProfile p) {
            return new SellerProfileView(p.getId(), p.getUserId(), p.getBusinessName(), p.getDescription(),
                    p.getCity(), p.getContactPhone(), p.getStatus(), p.getDocumentsNote(),
                    p.getRejectionReason(), p.getCreatedAt());
        }
    }

    public record FarmRequest(@NotBlank(message = "اسم المزرعة مطلوب") String name, String city,
                              Double latitude, Double longitude, String sizeNote, String description) {
    }

    public record FarmView(UUID id, String name, String city, Double latitude, Double longitude,
                           String sizeNote, String description) {
        public static FarmView from(Farm f) {
            return new FarmView(f.getId(), f.getName(), f.getCity(), f.getLatitude(), f.getLongitude(),
                    f.getSizeNote(), f.getDescription());
        }
    }

    public record StoreRequest(@NotBlank(message = "اسم المتجر مطلوب") String name, String description,
                               String city, Double latitude, Double longitude, String logoUrl) {
    }

    public record StoreView(UUID id, UUID sellerId, String name, String slug, String description,
                            String logoUrl, String city, Double latitude, Double longitude) {
        public static StoreView from(Store s) {
            return new StoreView(s.getId(), s.getSellerId(), s.getName(), s.getSlug(), s.getDescription(),
                    s.getLogoUrl(), s.getCity(), s.getLatitude(), s.getLongitude());
        }
    }

    public record PublicSellerView(UUID id, String businessName, String description, String city,
                                   StoreView store) {
    }

    public record PublicStoreView(StoreView store, String sellerName) {
    }
}
