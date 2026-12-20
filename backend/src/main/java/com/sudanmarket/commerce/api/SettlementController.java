package com.sudanmarket.commerce.api;

import com.sudanmarket.commerce.api.CommerceDtos.EarningsView;
import com.sudanmarket.commerce.api.CommerceDtos.SettlementRequest;
import com.sudanmarket.commerce.api.CommerceDtos.SettlementView;
import com.sudanmarket.commerce.application.SettlementService;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/seller")
@RequiredArgsConstructor
@PreAuthorize("hasRole('SELLER')")
public class SettlementController {

    private final SettlementService settlementService;
    private final CurrentUserService currentUser;

    @GetMapping("/earnings")
    public ApiResponse<EarningsView> earnings() {
        return ApiResponse.ok(settlementService.earnings(currentUser.getUserId()));
    }

    @GetMapping("/settlements")
    public ApiResponse<List<SettlementView>> settlements() {
        return ApiResponse.ok(settlementService.sellerSettlements(currentUser.getUserId()));
    }

    @PostMapping("/settlements")
    public ApiResponse<SettlementView> request(@RequestBody(required = false) SettlementRequest request) {
        return ApiResponse.ok(settlementService.request(currentUser.getUserId(),
                request == null ? null : request.notes()));
    }
}
