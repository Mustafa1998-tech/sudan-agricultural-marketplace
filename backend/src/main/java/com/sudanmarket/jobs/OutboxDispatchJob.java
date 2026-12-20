package com.sudanmarket.jobs;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.sudanmarket.notifications.application.NotificationService;
import com.sudanmarket.shared.outbox.NotificationPayload;
import com.sudanmarket.shared.outbox.OutboxEvent;
import com.sudanmarket.shared.outbox.OutboxEventRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

@Component
@ConditionalOnProperty(name = "app.scheduling.enabled", havingValue = "true")
@RequiredArgsConstructor
@Slf4j
public class OutboxDispatchJob {

    private static final int MAX_ATTEMPTS = 5;

    private final OutboxEventRepository outboxRepository;
    private final NotificationService notificationService;
    private final ObjectMapper objectMapper;

    @Scheduled(fixedDelayString = "${app.jobs.outbox-delay-ms:5000}")
    @Transactional
    public void dispatch() {
        List<OutboxEvent> events = outboxRepository.findTop100ByStatusOrderByCreatedAtAsc(OutboxEvent.Status.PENDING);
        for (OutboxEvent event : events) {
            try {
                NotificationPayload payload = objectMapper.readValue(event.getPayload(), NotificationPayload.class);
                notificationService.create(payload.recipientUserId(), payload.type(), payload.title(),
                        payload.body(), payload.referenceType(), payload.referenceId());
                event.setStatus(OutboxEvent.Status.SENT);
                event.setProcessedAt(Instant.now());
            } catch (Exception e) {
                event.setAttempts(event.getAttempts() + 1);
                String message = e.getMessage() == null ? e.getClass().getSimpleName() : e.getMessage();
                event.setLastError(message.length() > 1000 ? message.substring(0, 1000) : message);
                if (event.getAttempts() >= MAX_ATTEMPTS) {
                    event.setStatus(OutboxEvent.Status.FAILED);
                }
                log.warn("Outbox event {} failed (attempt {}): {}", event.getId(), event.getAttempts(), message);
            }
            outboxRepository.save(event);
        }
    }
}
