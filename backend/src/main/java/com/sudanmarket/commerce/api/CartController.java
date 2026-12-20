package com.sudanmarket.commerce.api;

import com.sudanmarket.commerce.api.CommerceDtos.AddCartItemRequest;
import com.sudanmarket.commerce.api.CommerceDtos.CartView;
import com.sudanmarket.commerce.api.CommerceDtos.UpdateCartItemRequest;
import com.sudanmarket.commerce.application.CartService;
import com.sudanmarket.shared.api.ApiResponse;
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
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/cart")
@RequiredArgsConstructor
@PreAuthorize("hasRole('BUYER')")
public class CartController {

    private final CartService cartService;
    private final CurrentUserService currentUser;

    @GetMapping
    public ApiResponse<CartView> view() {
        return ApiResponse.ok(cartService.view(currentUser.getUserId()));
    }

    @PostMapping("/items")
    public ApiResponse<CartView> add(@Valid @RequestBody AddCartItemRequest request) {
        return ApiResponse.ok(cartService.add(currentUser.getUserId(), request));
    }

    @PutMapping("/items/{id}")
    public ApiResponse<CartView> update(@PathVariable UUID id, @Valid @RequestBody UpdateCartItemRequest request) {
        return ApiResponse.ok(cartService.update(currentUser.getUserId(), id, request));
    }

    @DeleteMapping("/items/{id}")
    public ApiResponse<CartView> remove(@PathVariable UUID id) {
        return ApiResponse.ok(cartService.remove(currentUser.getUserId(), id));
    }
}
