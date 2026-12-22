package org.example.isproj.service;

import org.example.isproj.storage.OperationsStorage;
import org.example.isproj.storage.dto.IncidentRow;
import org.example.isproj.storage.dto.InspectionTaskRow;
import org.example.isproj.storage.dto.NotificationRow;
import org.example.isproj.storage.dto.RepairOrderRow;
import org.example.isproj.storage.dto.RepairTeamRow;
import org.springframework.stereotype.Service;

import java.util.List;

/** Application-level orchestration for deviation handling, inspections and repairs. */
@Service
public class IncidentService {
    private final OperationsStorage storage;

    public IncidentService(OperationsStorage storage) {
        this.storage = storage;
    }

    public List<IncidentRow> getActiveIncidents(Long nodeId) {
        if (nodeId != null && nodeId <= 0) throw new IllegalArgumentException("nodeId должен быть положительным");
        return storage.getActiveIncidents(nodeId);
    }

    public List<InspectionTaskRow> getInspectionTasks(String status) {
        return storage.getInspectionTasks(status);
    }

    public void createInspectionTask(long incidentId, String taskType, Long assignedTo) {
        requirePositive(incidentId, "incidentId");
        storage.createInspectionTask(incidentId, taskType, assignedTo);
    }

    public void completeInspectionTask(long taskId, long completedBy, String result) {
        requirePositive(taskId, "taskId");
        requirePositive(completedBy, "completedBy");
        storage.completeInspectionTask(taskId, completedBy, result);
    }

    public List<RepairTeamRow> getAvailableRepairTeams() {
        return storage.getAvailableRepairTeams();
    }

    public List<RepairOrderRow> getRepairOrders(Long teamId) {
        if (teamId != null && teamId <= 0) throw new IllegalArgumentException("teamId должен быть положительным");
        return storage.getRepairOrders(teamId);
    }

    public long createRepairOrder(long faultId, long teamId, long assignedBy) {
        requirePositive(faultId, "faultId");
        requirePositive(teamId, "teamId");
        requirePositive(assignedBy, "assignedBy");
        return storage.createRepairOrder(faultId, teamId, assignedBy);
    }

    public void assignRepairTeam(long orderId, long teamId, long assignedBy) {
        requirePositive(orderId, "orderId");
        requirePositive(teamId, "teamId");
        requirePositive(assignedBy, "assignedBy");
        storage.assignRepairTeam(orderId, teamId, assignedBy);
    }

    public void completeRepair(long orderId, String report) {
        requirePositive(orderId, "orderId");
        storage.completeRepairOrder(orderId, report);
    }

    public void recordDecision(long incidentId, Long variantId, long userId,
                               String decisionType, String description) {
        requirePositive(incidentId, "incidentId");
        requirePositive(userId, "userId");
        storage.recordDispatcherDecision(incidentId, variantId, userId, decisionType, description);
    }

    public List<NotificationRow> getNotifications(long userId, boolean unreadOnly) {
        requirePositive(userId, "userId");
        return storage.getNotifications(userId, unreadOnly);
    }

    private static void requirePositive(long value, String name) {
        if (value <= 0) throw new IllegalArgumentException(name + " должен быть положительным");
    }
}
