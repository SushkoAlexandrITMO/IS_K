package org.example.isproj.storage.dto;

import java.math.BigDecimal;

public record NodeRegistryRow(long nodeId, String name, String nodeType,
                              BigDecimal nominalPowerMw, BigDecimal allowedLoadMw,
                              String status, String location) {}
