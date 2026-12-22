package org.example.isproj.storage;

import org.example.isproj.storage.dto.MeasurementRow;
import org.example.isproj.storage.dto.NodeRow;
import org.example.isproj.storage.dto.NodeStatusRow;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Timestamp;
import java.time.OffsetDateTime;
import java.util.List;

/** Storage adapter for node state, telemetry, correction and outage use-cases. */
@Repository
public class NodeStorage {
    private final JdbcTemplate jdbc;

    public NodeStorage(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public List<NodeRow> getNodesForUser(long userId) {
        return jdbc.query("SELECT * FROM get_nodes_for_user(?) ORDER BY node_id",
                (rs, row) -> new NodeRow(rs.getLong("node_id"), rs.getString("name"),
                        rs.getString("node_type"), rs.getBigDecimal("nominal_power_mw"),
                        rs.getBigDecimal("allowed_load_mw"), rs.getString("status"),
                        rs.getString("location")), userId);
    }

    public List<NodeStatusRow> getNodeStatus(long nodeId) {
        return jdbc.query("SELECT * FROM get_node_status(?)",
                (rs, row) -> new NodeStatusRow(rs.getLong("node_id"), rs.getString("node_name"),
                        rs.getString("node_status"), rs.getLong("parameter_id"),
                        rs.getString("parameter_name"), rs.getString("parameter_unit"),
                        rs.getObject("measured_at", OffsetDateTime.class), rs.getBigDecimal("measured_value"),
                        rs.getBigDecimal("lower_bound"), rs.getBigDecimal("upper_bound"),
                        rs.getBigDecimal("allowed_tolerance"),
                        (Boolean) rs.getObject("is_within_setpoint"), rs.getLong("active_incidents")), nodeId);
    }

    public List<MeasurementRow> getMeasurementHistory(long nodeId, long parameterId,
                                                       OffsetDateTime from, OffsetDateTime until, int limit) {
        return jdbc.query("SELECT * FROM get_measurement_history(?, ?, ?, ?, ?)",
                (rs, row) -> new MeasurementRow(rs.getLong("measurement_id"), rs.getLong("node_id"),
                        rs.getLong("parameter_id"), rs.getObject("measured_at", OffsetDateTime.class),
                        rs.getBigDecimal("value"), rs.getString("source")),
                nodeId, parameterId, Timestamp.from(from.toInstant()), Timestamp.from(until.toInstant()), limit);
    }

    /** Inserts telemetry through the database routine; the deviation trigger runs in PostgreSQL. */
    public long recordTelemetry(long nodeId, long parameterId, java.math.BigDecimal value,
                                OffsetDateTime measuredAt) {
        return jdbc.queryForObject("SELECT record_telemetry(?, ?, ?, ?)", Long.class,
                nodeId, parameterId, value, Timestamp.from(measuredAt.toInstant()));
    }

    public void correctNodeData(long nodeId, long parameterId, java.math.BigDecimal value,
                                String reason, long changedBy, OffsetDateTime validFrom,
                                OffsetDateTime validUntil) {
        jdbc.update("CALL correct_node_data(?, ?, ?, ?, ?, ?, ?)", nodeId, parameterId,
                value, reason, changedBy, Timestamp.from(validFrom.toInstant()),
                validUntil == null ? null : Timestamp.from(validUntil.toInstant()));
    }

    public void registerOutage(long nodeId, String outageType, String affectedPart, Long incidentId) {
        jdbc.update("CALL register_outage(?, ?, ?, ?)", nodeId, outageType, affectedPart, incidentId);
    }

    public void confirmNodeRestoration(long nodeId) {
        jdbc.update("CALL confirm_node_restoration(?)", nodeId);
    }
}
