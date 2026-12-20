package com.sudanmarket.identity.api;

import com.sudanmarket.identity.api.IdentityDtos.AddressRequest;
import com.sudanmarket.identity.api.IdentityDtos.AddressView;
import com.sudanmarket.identity.api.IdentityDtos.UpdateProfileRequest;
import com.sudanmarket.identity.api.IdentityDtos.UserView;
import com.sudanmarket.identity.application.UserService;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/users/me")
@RequiredArgsConstructor
public class UserController {

    private final UserService userService;
    private final CurrentUserService currentUser;

    @GetMapping
    public ApiResponse<UserView> me() {
        return ApiResponse.ok(userService.me(currentUser.getUserId()));
    }

    @PutMapping
    public ApiResponse<UserView> update(@RequestBody UpdateProfileRequest request) {
        return ApiResponse.ok(userService.updateProfile(currentUser.getUserId(), request));
    }

    @GetMapping("/addresses")
    public ApiResponse<List<AddressView>> addresses() {
        return ApiResponse.ok(userService.addresses(currentUser.getUserId()));
    }

    @PostMapping("/addresses")
    public ApiResponse<AddressView> add(@Valid @RequestBody AddressRequest request) {
        return ApiResponse.ok(userService.addAddress(currentUser.getUserId(), request));
    }

    @PutMapping("/addresses/{id}")
    public ApiResponse<AddressView> update(@PathVariable UUID id, @Valid @RequestBody AddressRequest request) {
        return ApiResponse.ok(userService.updateAddress(currentUser.getUserId(), id, request));
    }

    @DeleteMapping("/addresses/{id}")
    public ApiResponse<Void> delete(@PathVariable UUID id) {
        userService.deleteAddress(currentUser.getUserId(), id);
        return ApiResponse.ok(null);
    }
}
