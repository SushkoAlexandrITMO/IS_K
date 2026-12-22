package org.example.isproj.service;

import org.example.isproj.storage.NodeStorage;
import org.example.isproj.storage.dto.MeasurementRow;
import org.example.isproj.storage.dto.NodeRow;
import org.example.isproj.storage.dto.NodeStatusRow;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;

/** Application-level orchestration for node monitoring and operator actions. */
@Service
public class NodeService {
    private final NodeStorage storage;

    public NodeService(NodeStorage storage) {
        this.storage = storage;
    }

    public List<NodeRow> getNodesForUser(long userId) {
        requirePositive(userId, "userId");
        return storage.getNodesForUser(userId);
    }

    public List<NodeStatusRow> getStatus(long nodeId) {
        requirePositive(nodeId, "nodeId");
        return storage.getNodeStatus(nodeId);
    }

    public List<MeasurementRow> getHistory(long nodeId, long parameterId,
                                           OffsetDateTime from, OffsetDateTime until, int limit) {
        requirePositive(nodeId, "nodeId");
        requirePositive(parameterId, "parameterId");
        if (from == null || until == null || !until.isAfter(from)) {
            throw new IllegalArgumentException("Период измерений задан неверно");
        }
        if (limit < 1 || limit > 1000) {
            throw new IllegalArgumentException("Лимит должен быть от 1 до 1000");
        }
        return storage.getMeasurementHistory(nodeId, parameterId, from, until, limit);
    }

    public long recordTelemetry(long nodeId, long parameterId, BigDecimal value, OffsetDateTime measuredAt) {
        requirePositive(nodeId, "nodeId");
        requirePositive(parameterId, "parameterId");
        if (value == null) throw new IllegalArgumentException("Не указано значение измерения");
        return storage.recordTelemetry(nodeId, parameterId, value,
                measuredAt == null ? OffsetDateTime.now() : measuredAt);
    }

    public void correctData(long nodeId, long parameterId, BigDecimal value, String reason,
                            long changedBy, OffsetDateTime validFrom, OffsetDateTime validUntil) {
        requirePositive(nodeId, "nodeId");
        requirePositive(parameterId, "parameterId");
        requirePositive(changedBy, "changedBy");
        if (value == null || reason == null || reason.isBlank()) {
            throw new IllegalArgumentException("Нужно указать значение и причину корректировки");
        }
        OffsetDateTime start = validFrom == null ? OffsetDateTime.now() : validFrom;
        if (validUntil != null && !validUntil.isAfter(start)) {
            throw new IllegalArgumentException("Окончание корректировки должно быть позже начала");
        }
        storage.correctNodeData(nodeId, parameterId, value, reason, changedBy, start, validUntil);
    }

    public void confirmRestoration(long nodeId) {
        requirePositive(nodeId, "nodeId");
        storage.confirmNodeRestoration(nodeId);
    }

    private static void requirePositive(long value, String name) {
        if (value <= 0) throw new IllegalArgumentException(name + " должен быть положительным");
    }
}
