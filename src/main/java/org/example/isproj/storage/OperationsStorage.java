package org.example.isproj.storage;

import org.example.isproj.storage.dto.IncidentRow;
import org.example.isproj.storage.dto.InspectionTaskRow;
import org.example.isproj.storage.dto.NotificationRow;
import org.example.isproj.storage.dto.OutageTransferRow;
import org.example.isproj.storage.dto.RepairOrderRow;
import org.example.isproj.storage.dto.RepairTeamRow;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.time.OffsetDateTime;
import java.util.List;

/** Storage adapter for deviation, inspection, dispatcher and repair use-cases. */
@Repository
public class OperationsStorage {
    private final JdbcTemplate jdbc;

    public OperationsStorage(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public List<IncidentRow> getActiveIncidents(Long nodeId) {
        return jdbc.query("SELECT * FROM get_active_incidents(?)",
                (rs, row) -> new IncidentRow(rs.getLong("incident_id"), rs.getLong("node_id"),
                        rs.getString("incident_type"), rs.getObject("detected_at", OffsetDateTime.class),
                        rs.getString("suspected_cause"), rs.getString("status"), rs.getString("description")),
                nodeId);
    }

    public List<InspectionTaskRow> getInspectionTasks(String status) {
        return jdbc.query("SELECT * FROM get_inspection_tasks(?)",
                (rs, row) -> new InspectionTaskRow(rs.getLong("task_id"), rs.getLong("incident_id"),
                        rs.getLong("node_id"), rs.getString("node_name"), rs.getString("task_type"),
                        rs.getObject("created_at", OffsetDateTime.class), rs.getString("result"),
                        rs.getString("status"), (Long) rs.getObject("assigned_to")), status);
    }

    public void createInspectionTask(long incidentId, String taskType, Long assignedTo) {
        jdbc.update("CALL create_inspection_task(?, ?, ?)", incidentId, taskType, assignedTo);
    }

    public void completeInspectionTask(long taskId, long completedBy, String result) {
        jdbc.update("CALL complete_inspection_task(?, ?, ?)", taskId, completedBy, result);
    }

    public List<RepairTeamRow> getAvailableRepairTeams() {
        return jdbc.query("SELECT * FROM get_available_repair_teams()",
                (rs, row) -> new RepairTeamRow(rs.getLong("team_id"), rs.getString("name"),
                        rs.getString("status")));
    }

    public List<RepairOrderRow> getRepairOrders(Long teamId) {
        return jdbc.query("SELECT * FROM get_repair_orders(?)",
                (rs, row) -> new RepairOrderRow(rs.getLong("repair_order_id"), rs.getLong("fault_id"),
                        rs.getLong("incident_id"), rs.getLong("node_id"), rs.getString("node_name"),
                        rs.getLong("team_id"), rs.getString("team_name"), rs.getLong("assigned_by"),
                        rs.getString("status"), rs.getObject("created_at", OffsetDateTime.class),
                        rs.getObject("closed_at", OffsetDateTime.class), rs.getString("work_report")), teamId);
    }

    public long createRepairOrder(long faultId, long teamId, long assignedBy) {
        return jdbc.queryForObject("SELECT create_repair_order(?, ?, ?)", Long.class,
                faultId, teamId, assignedBy);
    }

    public void assignRepairTeam(long orderId, long teamId, long assignedBy) {
        jdbc.update("CALL assign_repair_team(?, ?, ?)", orderId, teamId, assignedBy);
    }

    public void completeRepairOrder(long orderId, String report) {
        jdbc.update("CALL complete_repair_order(?, ?)", orderId, report);
    }

    public void recordDispatcherDecision(long incidentId, Long variantId, long userId,
                                         String decisionType, String description) {
        jdbc.update("CALL record_dispatcher_decision(?, ?, ?, ?, ?)", incidentId,
                variantId, userId, decisionType, description);
    }

    public List<NotificationRow> getNotifications(long userId, boolean unreadOnly) {
        return jdbc.query("SELECT * FROM get_user_notifications(?, ?)",
                (rs, row) -> new NotificationRow(rs.getLong("notification_id"),
                        (Long) rs.getObject("incident_id"), rs.getString("notification_type"),
                        rs.getString("message"), rs.getObject("created_at", OffsetDateTime.class),
                        rs.getBoolean("is_read")), userId, unreadOnly);
    }

    public long createOutagePlan(long nodeId, long incidentId, long dispatcherId) {
        return jdbc.queryForObject("SELECT create_outage_plan(?, ?, ?)", Long.class,
                nodeId, incidentId, dispatcherId);
    }

    public List<OutageTransferRow> getPendingOutageTransfers(long neighborNodeId) {
        return jdbc.query("SELECT * FROM get_pending_outage_transfers(?)",
                (rs, row) -> new OutageTransferRow(rs.getLong("plan_id"),
                        rs.getLong("source_node_id"), rs.getString("source_node_name"),
                        rs.getLong("neighbor_node_id"), rs.getBigDecimal("max_transfer_mw"),
                        rs.getBigDecimal("source_load_mw"),
                        rs.getObject("created_at", OffsetDateTime.class), rs.getString("incident_type")),
                neighborNodeId);
    }

    public void respondToOutageTransfer(long planId, long neighborNodeId, long operatorId,
                                        boolean accepted, java.math.BigDecimal offeredMw) {
        jdbc.update("CALL respond_to_outage_transfer(?, ?, ?, ?, ?)", planId,
                neighborNodeId, operatorId, accepted, offeredMw);
    }

    public void approveOutagePlan(long planId, long dispatcherId, String outageType, String affectedPart) {
        jdbc.update("CALL approve_outage_plan(?, ?, ?, ?)", planId,
                dispatcherId, outageType, affectedPart);
    }

    public void confirmOutageExecution(long planId, long operatorId) {
        jdbc.update("CALL confirm_outage_execution(?, ?)", planId, operatorId);
    }
}
