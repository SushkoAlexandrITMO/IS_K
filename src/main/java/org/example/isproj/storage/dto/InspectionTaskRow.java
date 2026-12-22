package org.example.isproj.storage.dto;

import java.time.OffsetDateTime;

public record InspectionTaskRow(long taskId, long incidentId, long nodeId, String nodeName,
                                String taskType, OffsetDateTime createdAt, String result,
                                String status, Long assignedTo) {}
