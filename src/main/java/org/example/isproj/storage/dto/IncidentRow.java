package org.example.isproj.storage.dto;

import java.time.OffsetDateTime;

public record IncidentRow(long incidentId, long nodeId, String incidentType,
                          OffsetDateTime detectedAt, String suspectedCause,
                          String status, String description) {}
