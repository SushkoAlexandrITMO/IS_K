package org.example.isproj.storage.dto;

import java.math.BigDecimal;
import java.time.OffsetDateTime;

public record OutageTransferRow(long planId, long sourceNodeId, String sourceNodeName,
                                long neighborNodeId, BigDecimal maxTransferMw,
                                BigDecimal sourceLoadMw, OffsetDateTime createdAt,
                                String incidentType) {}
