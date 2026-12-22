CREATE INDEX idx_measurement_node_parameter_time
    ON measurement (node_id, parameter_id, measured_at DESC);
CREATE INDEX idx_measurement_time
    ON measurement (measured_at DESC);
CREATE INDEX idx_incident_open_by_node
    ON incident (node_id, detected_at DESC)
    WHERE status IN ('open','investigating','in_repair','awaiting_check');
CREATE INDEX idx_incident_status_time
    ON incident (status, detected_at DESC);
CREATE INDEX idx_incident_type_time
    ON incident (incident_type, detected_at DESC);
CREATE INDEX idx_incident_measurement_measurement
    ON incident_measurement (measurement_id);
CREATE INDEX idx_task_status_created
    ON inspection_task (status, created_at DESC);
CREATE INDEX idx_repair_order_status_created
    ON repair_order (status, created_at DESC);
CREATE INDEX idx_repair_order_team_status
    ON repair_order (team_id, status);
CREATE INDEX idx_outage_active_node
    ON outage (node_id, started_at DESC)
    WHERE status = 'active';
CREATE INDEX idx_variant_incident_status
    ON redistribution_variant (incident_id, status, calculated_at DESC);
CREATE INDEX idx_variant_node_node
    ON variant_node (node_id);
CREATE INDEX idx_decision_incident_time
    ON dispatcher_decision (incident_id, decided_at DESC);
CREATE INDEX idx_notification_unread_user
    ON notification (user_id, created_at DESC)
    WHERE is_read = FALSE;
CREATE INDEX idx_audit_object_time
    ON audit_log (object_type, object_id, occurred_at DESC);
CREATE INDEX idx_audit_user_time
    ON audit_log (user_id, occurred_at DESC);
CREATE INDEX idx_correction_node_parameter_period
    ON data_correction (node_id, parameter_id, valid_from DESC, valid_until);
