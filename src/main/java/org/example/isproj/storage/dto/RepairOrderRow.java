package org.example.isproj.storage.dto;

import java.time.OffsetDateTime;

public record RepairOrderRow(long repairOrderId, long faultId, long incidentId, long nodeId,
                             String nodeName, long teamId, String teamName, long assignedBy,
                             String status, OffsetDateTime createdAt, OffsetDateTime closedAt,
                             String workReport) {}
