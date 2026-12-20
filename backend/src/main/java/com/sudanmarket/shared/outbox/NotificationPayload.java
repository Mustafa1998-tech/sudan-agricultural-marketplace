package com.sudanmarket.shared.outbox;

import java.util.UUID;

public record NotificationPayload(UUID recipientUserId, String type, String title, String body,
                                  String referenceType, UUID referenceId) {
}
