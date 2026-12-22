package org.example.isproj.api;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import org.example.isproj.service.NodeService;
import org.example.isproj.storage.dto.MeasurementRow;
import org.example.isproj.storage.dto.NodeRow;
import org.example.isproj.storage.dto.NodeStatusRow;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;

@RestController
@RequestMapping("/api")
public class NodeController {
    private final NodeService service;

    public NodeController(NodeService service) {
        this.service = service;
    }

    @GetMapping("/users/{userId}/nodes")
    public List<NodeRow> nodesForUser(@PathVariable long userId) {
        return service.getNodesForUser(userId);
    }

    @GetMapping("/nodes/{nodeId}/status")
    public List<NodeStatusRow> status(@PathVariable long nodeId) {
        return service.getStatus(nodeId);
    }

    @GetMapping("/nodes/{nodeId}/measurements")
    public List<MeasurementRow> history(@PathVariable long nodeId,
                                        @RequestParam long parameterId,
                                        @RequestParam OffsetDateTime from,
                                        @RequestParam OffsetDateTime until,
                                        @RequestParam(defaultValue = "100") int limit) {
        return service.getHistory(nodeId, parameterId, from, until, limit);
    }

    @PostMapping("/nodes/{nodeId}/telemetry")
    public long telemetry(@PathVariable long nodeId, @Valid @RequestBody TelemetryRequest request) {
        return service.recordTelemetry(nodeId, request.parameterId(), request.value(), request.measuredAt());
    }

    @PostMapping("/nodes/{nodeId}/corrections")
    public void correct(@PathVariable long nodeId, @Valid @RequestBody CorrectionRequest request) {
        service.correctData(nodeId, request.parameterId(), request.value(), request.reason(),
                request.changedBy(), request.validFrom(), request.validUntil());
    }

    @PostMapping("/nodes/{nodeId}/restoration/confirm")
    public void confirmRestoration(@PathVariable long nodeId) {
        service.confirmRestoration(nodeId);
    }

    public record TelemetryRequest(@Positive long parameterId, @NotNull BigDecimal value,
                                   OffsetDateTime measuredAt) {}

    public record CorrectionRequest(@Positive long parameterId, @NotNull BigDecimal value,
                                    @NotBlank String reason, @Positive long changedBy,
                                    OffsetDateTime validFrom, OffsetDateTime validUntil) {}

}
