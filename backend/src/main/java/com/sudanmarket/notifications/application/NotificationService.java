package com.sudanmarket.notifications.application;

import com.sudanmarket.commerce.api.CommerceDtos.NotificationView;
import com.sudanmarket.notifications.domain.Notification;
import com.sudanmarket.notifications.domain.NotificationRepository;
import com.sudanmarket.shared.api.PageResponse;
import com.sudanmarket.shared.error.ApiException;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
@RequiredArgsConstructor
public class NotificationService {

    private final NotificationRepository repository;

    @Transactional
    public Notification create(UUID userId, String type, String title, String body,
                               String referenceType, UUID referenceId) {
        Notification n = new Notification();
        n.setUserId(userId);
        n.setType(type);
        n.setTitle(title);
        n.setBody(body);
        n.setReferenceType(referenceType);
        n.setReferenceId(referenceId);
        return repository.save(n);
    }

    public PageResponse<NotificationView> list(UUID userId, int page, int size) {
        return PageResponse.from(repository.findByUserIdOrderByCreatedAtDesc(userId,
                        PageRequest.of(page, Math.min(size, 50), Sort.by(Sort.Direction.DESC, "createdAt"))),
                this::toView);
    }

    public long unreadCount(UUID userId) {
        return repository.countByUserIdAndIsReadFalse(userId);
    }

    @Transactional
    public NotificationView markRead(UUID userId, UUID id) {
        Notification n = repository.findByIdAndUserId(id, userId)
                .orElseThrow(() -> ApiException.notOwner());
        n.setRead(true);
        return toView(repository.save(n));
    }

    private NotificationView toView(Notification n) {
        return new NotificationView(n.getId(), n.getType(), n.getTitle(), n.getBody(),
                n.getReferenceType(), n.getReferenceId(), n.isRead(), n.getCreatedAt());
    }
}
