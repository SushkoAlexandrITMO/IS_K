package org.example.isproj.api;

import com.fasterxml.jackson.databind.JsonNode;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import org.example.isproj.service.NodeRegistryService;
import org.example.isproj.storage.dto.NodeRegistryRow;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;
import java.util.List;

@RestController
@RequestMapping("/api/admin/nodes")
public class NodeRegistryController {
    private final NodeRegistryService service;

    public NodeRegistryController(NodeRegistryService service) {
        this.service = service;
    }

    @GetMapping
    public List<NodeRegistryRow> list(@RequestParam(required = false) String nodeType,
                                      @RequestParam(required = false) String status) {
        return service.getNodes(nodeType, status);
    }

    @PostMapping
    public long create(@Valid @RequestBody NodeConfigurationRequest request) {
        return save(null, request);
    }

    @PutMapping
    public long update(@RequestParam @Positive Long nodeId,
                       @Valid @RequestBody NodeConfigurationRequest request) {
        return save(nodeId, request);
    }

    private long save(Long nodeId, NodeConfigurationRequest request) {
        return service.save(nodeId, request.adminId(), request.name(), request.nodeType(),
                request.nominalPowerMw(), request.allowedLoadMw(), request.status(),
                request.location(), request.lines(), request.setpoints());
    }

    public record NodeConfigurationRequest(@Positive long adminId,
                                            @NotBlank String name,
                                            @NotBlank String nodeType,
                                            @NotNull BigDecimal nominalPowerMw,
                                            @NotNull BigDecimal allowedLoadMw,
                                            @NotBlank String status,
                                            @NotBlank String location,
                                            @NotNull JsonNode lines,
                                            @NotNull JsonNode setpoints) {}
}
