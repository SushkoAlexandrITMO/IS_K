package org.example.isproj.storage.dto;

import java.math.BigDecimal;
import java.time.OffsetDateTime;

public record MeasurementRow(long measurementId, long nodeId, long parameterId,
                            OffsetDateTime measuredAt, BigDecimal value, String source) {}
