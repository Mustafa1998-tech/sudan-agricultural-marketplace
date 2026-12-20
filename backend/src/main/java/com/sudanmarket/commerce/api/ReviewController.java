package com.sudanmarket.commerce.api;

import com.sudanmarket.commerce.api.CommerceDtos.ReviewRequest;
import com.sudanmarket.commerce.api.CommerceDtos.ReviewView;
import com.sudanmarket.commerce.application.ReviewService;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
@RequiredArgsConstructor
public class ReviewController {

    private final ReviewService reviewService;
    private final CurrentUserService currentUser;

    @PostMapping("/reviews")
    @PreAuthorize("hasRole('BUYER')")
    public ResponseEntity<ApiResponse<ReviewView>> add(@Valid @RequestBody ReviewRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.ok(reviewService.add(currentUser.getUserId(), request)));
    }

    @GetMapping("/public/products/{productId}/reviews")
    public ApiResponse<PageResponse<ReviewView>> productReviews(@PathVariable UUID productId,
                                                                @RequestParam(defaultValue = "0") int page,
                                                                @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(reviewService.productReviews(productId, page, size));
    }
}
