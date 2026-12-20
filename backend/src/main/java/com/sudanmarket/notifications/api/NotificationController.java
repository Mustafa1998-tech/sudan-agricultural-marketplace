package com.sudanmarket.notifications.api;

import com.sudanmarket.commerce.api.CommerceDtos.NotificationView;
import com.sudanmarket.notifications.application.NotificationService;
import com.sudanmarket.shared.api.ApiResponse;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.security.CurrentUserService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/notifications")
@RequiredArgsConstructor
public class NotificationController {

    private final NotificationService notificationService;
    private final CurrentUserService currentUser;

    @GetMapping
    public ApiResponse<PageResponse<NotificationView>> list(@RequestParam(defaultValue = "0") int page,
                                                            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(notificationService.list(currentUser.getUserId(), page, size));
    }

    @GetMapping("/unread-count")
    public ApiResponse<Map<String, Long>> unreadCount() {
        return ApiResponse.ok(Map.of("count", notificationService.unreadCount(currentUser.getUserId())));
    }

    @PutMapping("/{id}/read")
    public ApiResponse<NotificationView> markRead(@PathVariable UUID id) {
        return ApiResponse.ok(notificationService.markRead(currentUser.getUserId(), id));
    }
}
