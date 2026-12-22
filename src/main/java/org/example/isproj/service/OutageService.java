package org.example.isproj.service;

import org.example.isproj.storage.OperationsStorage;
import org.example.isproj.storage.dto.OutageTransferRow;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.util.List;

/** Coordinates the UC-08 outage plan; load and capacity decisions stay in PL/pgSQL. */
@Service
public class OutageService {
    private final OperationsStorage storage;

    public OutageService(OperationsStorage storage) {
        this.storage = storage;
    }

    public long createPlan(long nodeId, long incidentId, long dispatcherId) {
        requirePositive(nodeId, "nodeId");
        requirePositive(incidentId, "incidentId");
        requirePositive(dispatcherId, "dispatcherId");
        return storage.createOutagePlan(nodeId, incidentId, dispatcherId);
    }

    public List<OutageTransferRow> getPendingTransfers(long neighborNodeId) {
        requirePositive(neighborNodeId, "neighborNodeId");
        return storage.getPendingOutageTransfers(neighborNodeId);
    }

    public void respond(long planId, long neighborNodeId, long operatorId,
                        boolean accepted, BigDecimal offeredMw) {
        requirePositive(planId, "planId");
        requirePositive(neighborNodeId, "neighborNodeId");
        requirePositive(operatorId, "operatorId");
        storage.respondToOutageTransfer(planId, neighborNodeId, operatorId,
                accepted, offeredMw == null ? BigDecimal.ZERO : offeredMw);
    }

    public void approve(long planId, long dispatcherId, String outageType, String affectedPart) {
        requirePositive(planId, "planId");
        requirePositive(dispatcherId, "dispatcherId");
        storage.approveOutagePlan(planId, dispatcherId, outageType, affectedPart);
    }

    public void confirmExecution(long planId, long operatorId) {
        requirePositive(planId, "planId");
        requirePositive(operatorId, "operatorId");
        storage.confirmOutageExecution(planId, operatorId);
    }

    private static void requirePositive(long value, String name) {
        if (value <= 0) throw new IllegalArgumentException(name + " должен быть положительным");
    }
}
