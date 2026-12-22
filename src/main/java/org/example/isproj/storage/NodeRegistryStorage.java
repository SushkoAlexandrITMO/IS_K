package org.example.isproj.storage;

import org.example.isproj.storage.dto.NodeRegistryRow;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.util.List;

/** Storage adapter for UC-17 node, transmission-line and setpoint administration. */
@Repository
public class NodeRegistryStorage {
    private final JdbcTemplate jdbc;

    public NodeRegistryStorage(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public List<NodeRegistryRow> getNodeRegistry(String nodeType, String status) {
        return jdbc.query("SELECT * FROM get_node_registry(?, ?)",
                (rs, row) -> new NodeRegistryRow(rs.getLong("node_id"), rs.getString("name"),
                        rs.getString("node_type"), rs.getBigDecimal("nominal_power_mw"),
                        rs.getBigDecimal("allowed_load_mw"), rs.getString("status"),
                        rs.getString("location")), nodeType, status);
    }

    /** JSON arguments use the shapes documented in 13_uc17_node_registry.sql. */
    public long saveNodeConfiguration(Long nodeId, long adminId, String name, String nodeType,
                                      BigDecimal nominalPowerMw, BigDecimal allowedLoadMw,
                                      String status, String location, String linesJson,
                                      String setpointsJson) {
        return jdbc.queryForObject(
                "SELECT save_node_configuration(?, ?, ?, ?, ?, ?, ?, ?, ?::jsonb, ?::jsonb)",
                Long.class, nodeId, adminId, name, nodeType, nominalPowerMw,
                allowedLoadMw, status, location, linesJson, setpointsJson);
    }
}
