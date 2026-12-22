package org.example.isproj.service;

import com.fasterxml.jackson.databind.JsonNode;
import org.example.isproj.storage.NodeRegistryStorage;
import org.example.isproj.storage.dto.NodeRegistryRow;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.util.List;

/** Application service for the administrator's UC-17 node registry. */
@Service
public class NodeRegistryService {
    private final NodeRegistryStorage storage;

    public NodeRegistryService(NodeRegistryStorage storage) {
        this.storage = storage;
    }

    public List<NodeRegistryRow> getNodes(String nodeType, String status) {
        return storage.getNodeRegistry(nodeType, status);
    }

    public long save(Long nodeId, long adminId, String name, String nodeType,
                     BigDecimal nominalPowerMw, BigDecimal allowedLoadMw,
                     String status, String location, JsonNode lines, JsonNode setpoints) {
        if (adminId <= 0) throw new IllegalArgumentException("adminId должен быть положительным");
        if (lines == null || !lines.isArray() || setpoints == null || !setpoints.isArray()) {
            throw new IllegalArgumentException("Связи и уставки должны быть JSON-массивами");
        }
        return storage.saveNodeConfiguration(nodeId, adminId, name, nodeType,
                nominalPowerMw, allowedLoadMw, status, location, lines.toString(), setpoints.toString());
    }
}
