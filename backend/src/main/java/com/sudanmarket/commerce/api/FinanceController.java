package com.sudanmarket.commerce.api;

import com.sudanmarket.commerce.api.CommerceDtos.LedgerEntryView;
import com.sudanmarket.commerce.api.CommerceDtos.LedgerSummaryView;
import com.sudanmarket.commerce.api.CommerceDtos.PaymentRejectRequest;
import com.sudanmarket.commerce.api.CommerceDtos.PaymentView;
import com.sudanmarket.commerce.api.CommerceDtos.SettlementCompleteRequest;
import com.sudanmarket.commerce.api.CommerceDtos.SettlementView;
import com.sudanmarket.commerce.application.LedgerService;
import com.sudanmarket.commerce.application.PaymentService;
import com.sudanmarket.commerce.application.SettlementService;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/finance")
@RequiredArgsConstructor
@PreAuthorize("hasRole('FINANCIAL_ADMIN')")
public class FinanceController {

    private final PaymentService paymentService;
    private final SettlementService settlementService;
    private final LedgerService ledgerService;
    private final CurrentUserService currentUser;

    // ---------------------------------------------------------- payments
    @GetMapping("/payments")
    public ApiResponse<PageResponse<PaymentView>> payments(@RequestParam(required = false) String status,
                                                           @RequestParam(defaultValue = "0") int page,
                                                           @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(paymentService.list(status, page, size));
    }

    @PostMapping("/payments/{id}/verify")
    public ApiResponse<PaymentView> verify(@PathVariable UUID id) {
        return ApiResponse.ok(paymentService.verify(currentUser.getUserId(), id));
    }

    @PostMapping("/payments/{id}/reject")
    public ApiResponse<PaymentView> reject(@PathVariable UUID id,
                                           @Valid @RequestBody PaymentRejectRequest request) {
        return ApiResponse.ok(paymentService.reject(currentUser.getUserId(), id, request.reason()));
    }

    @GetMapping("/payments/{id}/receipt-url")
    public ApiResponse<Map<String, String>> receiptUrl(@PathVariable UUID id) {
        return ApiResponse.ok(Map.of("url", paymentService.receiptUrl(id)));
    }

    // ---------------------------------------------------------- ledger (read-only)
    @GetMapping("/ledger")
    public ApiResponse<PageResponse<LedgerEntryView>> ledger(@RequestParam(defaultValue = "0") int page,
                                                             @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(ledgerService.entries(page, size));
    }

    @GetMapping("/ledger/summary")
    public ApiResponse<LedgerSummaryView> ledgerSummary() {
        return ApiResponse.ok(ledgerService.summary());
    }

    // ---------------------------------------------------------- settlements
    @GetMapping("/settlements")
    public ApiResponse<PageResponse<SettlementView>> settlements(@RequestParam(required = false) String status,
                                                                 @RequestParam(defaultValue = "0") int page,
                                                                 @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(settlementService.financeList(status, page, size));
    }

    @PostMapping("/settlements/{id}/approve")
    public ApiResponse<SettlementView> approveSettlement(@PathVariable UUID id) {
        return ApiResponse.ok(settlementService.approve(currentUser.getUserId(), id));
    }

    @PostMapping("/settlements/{id}/reject")
    public ApiResponse<SettlementView> rejectSettlement(@PathVariable UUID id,
                                                        @Valid @RequestBody PaymentRejectRequest request) {
        return ApiResponse.ok(settlementService.reject(currentUser.getUserId(), id, request.reason()));
    }

    @PostMapping("/settlements/{id}/process")
    public ApiResponse<SettlementView> processSettlement(@PathVariable UUID id) {
        return ApiResponse.ok(settlementService.process(currentUser.getUserId(), id));
    }

    @PostMapping("/settlements/{id}/complete")
    public ApiResponse<SettlementView> completeSettlement(@PathVariable UUID id,
                                                          @Valid @RequestBody SettlementCompleteRequest request) {
        return ApiResponse.ok(settlementService.complete(currentUser.getUserId(), id,
                request.transferReference(), request.transferMethod()));
    }
}
