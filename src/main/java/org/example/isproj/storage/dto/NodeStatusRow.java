package org.example.isproj.storage.dto;

import java.math.BigDecimal;
import java.time.OffsetDateTime;

public record NodeStatusRow(long nodeId, String nodeName, String nodeStatus, long parameterId,
                            String parameterName, String parameterUnit, OffsetDateTime measuredAt,
                            BigDecimal measuredValue, BigDecimal lowerBound, BigDecimal upperBound,
                            BigDecimal allowedTolerance, Boolean withinSetpoint, long activeIncidents) {}
