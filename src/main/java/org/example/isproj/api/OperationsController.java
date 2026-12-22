package org.example.isproj.api;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import org.example.isproj.service.IncidentService;
import org.example.isproj.service.OutageService;
import org.example.isproj.storage.dto.IncidentRow;
import org.example.isproj.storage.dto.InspectionTaskRow;
import org.example.isproj.storage.dto.NotificationRow;
import org.example.isproj.storage.dto.OutageTransferRow;
import org.example.isproj.storage.dto.RepairOrderRow;
import org.example.isproj.storage.dto.RepairTeamRow;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;
import java.util.List;

@RestController
@RequestMapping("/api")
public class OperationsController {
    private final IncidentService incidents;
    private final OutageService outages;

    public OperationsController(IncidentService incidents, OutageService outages) {
        this.incidents = incidents;
        this.outages = outages;
    }

    @GetMapping("/incidents")
    public List<IncidentRow> activeIncidents(@RequestParam(required = false) Long nodeId) {
        return incidents.getActiveIncidents(nodeId);
    }

    @GetMapping("/inspections")
    public List<InspectionTaskRow> inspections(@RequestParam(required = false) String status) {
        return incidents.getInspectionTasks(status);
    }

    @PostMapping("/incidents/{incidentId}/inspections")
    public void createInspection(@PathVariable long incidentId,
                                 @Valid @RequestBody CreateInspectionRequest request) {
        incidents.createInspectionTask(incidentId, request.taskType(), request.assignedTo());
    }

    @PostMapping("/inspections/{taskId}/complete")
    public void completeInspection(@PathVariable long taskId,
                                   @Valid @RequestBody CompleteInspectionRequest request) {
        incidents.completeInspectionTask(taskId, request.completedBy(), request.result());
    }

    @GetMapping("/repair-teams/available")
    public List<RepairTeamRow> availableTeams() {
        return incidents.getAvailableRepairTeams();
    }

    @GetMapping("/repair-orders")
    public List<RepairOrderRow> repairOrders(@RequestParam(required = false) Long teamId) {
        return incidents.getRepairOrders(teamId);
    }

    @PostMapping("/repair-orders")
    public long createRepairOrder(@Valid @RequestBody CreateRepairOrderRequest request) {
        return incidents.createRepairOrder(request.faultId(), request.teamId(), request.assignedBy());
    }

    @PostMapping("/repair-orders/{orderId}/assign")
    public void assignRepairTeam(@PathVariable long orderId,
                                 @Valid @RequestBody AssignRepairTeamRequest request) {
        incidents.assignRepairTeam(orderId, request.teamId(), request.assignedBy());
    }

    @PostMapping("/repair-orders/{orderId}/complete")
    public void completeRepair(@PathVariable long orderId,
                               @Valid @RequestBody CompleteRepairRequest request) {
        incidents.completeRepair(orderId, request.workReport());
    }

    @PostMapping("/incidents/{incidentId}/decisions")
    public void decision(@PathVariable long incidentId,
                         @Valid @RequestBody DecisionRequest request) {
        incidents.recordDecision(incidentId, request.variantId(), request.userId(),
                request.decisionType(), request.description());
    }

    @GetMapping("/users/{userId}/notifications")
    public List<NotificationRow> notifications(@PathVariable long userId,
                                               @RequestParam(defaultValue = "false") boolean unreadOnly) {
        return incidents.getNotifications(userId, unreadOnly);
    }

    // UC-08 lifecycle: create -> neighbor responses -> dispatcher approval -> operator confirmation.
    @PostMapping("/outage-plans")
    public long createOutagePlan(@Valid @RequestBody CreateOutagePlanRequest request) {
        return outages.createPlan(request.nodeId(), request.incidentId(), request.dispatcherId());
    }

    @GetMapping("/nodes/{neighborNodeId}/outage-transfers")
    public List<OutageTransferRow> pendingOutageTransfers(@PathVariable long neighborNodeId) {
        return outages.getPendingTransfers(neighborNodeId);
    }

    @PostMapping("/outage-plans/{planId}/responses")
    public void respondToOutageTransfer(@PathVariable long planId,
                                        @Valid @RequestBody OutageResponseRequest request) {
        outages.respond(planId, request.neighborNodeId(), request.operatorId(),
                request.accepted(), request.offeredMw());
    }

    @PostMapping("/outage-plans/{planId}/approve")
    public void approveOutagePlan(@PathVariable long planId,
                                  @Valid @RequestBody ApproveOutageRequest request) {
        outages.approve(planId, request.dispatcherId(), request.outageType(), request.affectedPart());
    }

    @PostMapping("/outage-plans/{planId}/confirm-execution")
    public void confirmOutageExecution(@PathVariable long planId,
                                       @Valid @RequestBody ConfirmOutageRequest request) {
        outages.confirmExecution(planId, request.operatorId());
    }

    public record CreateInspectionRequest(@NotBlank String taskType, Long assignedTo) {}
    public record CompleteInspectionRequest(@Positive long completedBy, @NotBlank String result) {}
    public record CreateRepairOrderRequest(@Positive long faultId, @Positive long teamId,
                                           @Positive long assignedBy) {}
    public record AssignRepairTeamRequest(@Positive long teamId, @Positive long assignedBy) {}
    public record CompleteRepairRequest(@NotBlank String workReport) {}
    public record DecisionRequest(Long variantId, @Positive long userId,
                                  @NotBlank String decisionType, String description) {}
    public record CreateOutagePlanRequest(@Positive long nodeId, @Positive long incidentId,
                                          @Positive long dispatcherId) {}
    public record OutageResponseRequest(@Positive long neighborNodeId, @Positive long operatorId,
                                        boolean accepted, BigDecimal offeredMw) {}
    public record ApproveOutageRequest(@Positive long dispatcherId, @NotBlank String outageType,
                                       String affectedPart) {}
    public record ConfirmOutageRequest(@Positive long operatorId) {}
}
