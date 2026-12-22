package org.example.isproj.storage.dto;

import java.time.OffsetDateTime;

public record NotificationRow(long notificationId, Long incidentId, String notificationType,
                              String message, OffsetDateTime createdAt, boolean read) {}
