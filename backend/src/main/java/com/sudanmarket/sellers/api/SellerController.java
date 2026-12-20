package com.sudanmarket.sellers.api;

import com.sudanmarket.sellers.api.SellerDtos.FarmRequest;
import com.sudanmarket.sellers.api.SellerDtos.FarmView;
import com.sudanmarket.sellers.api.SellerDtos.OnboardingRequest;
import com.sudanmarket.sellers.api.SellerDtos.SellerProfileView;
import com.sudanmarket.sellers.api.SellerDtos.StoreRequest;
import com.sudanmarket.sellers.api.SellerDtos.StoreView;
import com.sudanmarket.sellers.application.SellerService;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/seller")
@RequiredArgsConstructor
@PreAuthorize("hasRole('SELLER')")
public class SellerController {

    private final SellerService sellerService;
    private final CurrentUserService currentUser;

    @PostMapping("/onboarding")
    public ApiResponse<SellerProfileView> onboard(@Valid @RequestBody OnboardingRequest request) {
        return ApiResponse.ok(sellerService.onboard(currentUser.getUserId(), request));
    }

    @GetMapping("/profile")
    public ApiResponse<SellerProfileView> profile() {
        return ApiResponse.ok(sellerService.profile(currentUser.getUserId()));
    }

    @GetMapping("/farms")
    public ApiResponse<List<FarmView>> farms() {
        return ApiResponse.ok(sellerService.farms(currentUser.getUserId()));
    }

    @PostMapping("/farms")
    public ApiResponse<FarmView> addFarm(@Valid @RequestBody FarmRequest request) {
        return ApiResponse.ok(sellerService.addFarm(currentUser.getUserId(), request));
    }

    @GetMapping("/store")
    public ApiResponse<StoreView> store() {
        return ApiResponse.ok(sellerService.store(currentUser.getUserId()));
    }

    @PostMapping("/stores")
    public ApiResponse<StoreView> createStore(@Valid @RequestBody StoreRequest request) {
        return ApiResponse.ok(sellerService.createOrUpdateStore(currentUser.getUserId(), request));
    }

    @PutMapping("/store")
    public ApiResponse<StoreView> updateStore(@Valid @RequestBody StoreRequest request) {
        return ApiResponse.ok(sellerService.createOrUpdateStore(currentUser.getUserId(), request));
    }
}
