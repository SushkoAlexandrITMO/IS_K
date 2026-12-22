-- API базы данных для вызова из Spring JDBC.
-- Выполнять после 02_schema.sql, 03_indexes.sql и 04_routines.sql.
-- Правила изменения данных остаются в PL/pgSQL; Java вызывает эти routines.

BEGIN;

-- Просмотр узлов, доступных оператору/обслуживающему персоналу.
CREATE OR REPLACE FUNCTION get_nodes_for_user(p_user_id BIGINT)
RETURNS TABLE (
    node_id BIGINT, name VARCHAR(200), node_type VARCHAR(20),
    nominal_power_mw NUMERIC(12,3), allowed_load_mw NUMERIC(12,3),
    status VARCHAR(20), location TEXT
)
LANGUAGE plpgsql STABLE AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM app_user u WHERE u.user_id=p_user_id AND u.is_active) THEN
        RAISE EXCEPTION 'Активный пользователь не найден';
    END IF;
    RETURN QUERY
    SELECT n.node_id, n.name, n.node_type, n.nominal_power_mw,
           n.allowed_load_mw, n.status, n.location
    FROM node n
    JOIN app_user u ON u.user_id=p_user_id
    WHERE u.role='administrator'
       OR EXISTS (SELECT 1 FROM user_node un
                  WHERE un.user_id=p_user_id AND un.node_id=n.node_id)
    ORDER BY n.node_id;
END;
$$;

-- Просмотр истории телеметрии. Окончание интервала не включается.
CREATE OR REPLACE FUNCTION get_measurement_history(
    p_node_id BIGINT, p_parameter_id BIGINT,
    p_from TIMESTAMPTZ, p_until TIMESTAMPTZ, p_limit INTEGER DEFAULT 100
)
RETURNS TABLE (
    measurement_id BIGINT, node_id BIGINT, parameter_id BIGINT,
    measured_at TIMESTAMPTZ, value NUMERIC(16,5), source VARCHAR(30)
)
LANGUAGE plpgsql STABLE AS $$
BEGIN
    IF p_from IS NULL OR p_until IS NULL OR p_until <= p_from THEN
        RAISE EXCEPTION 'Некорректный период измерений';
    END IF;
    IF p_limit < 1 OR p_limit > 1000 THEN
        RAISE EXCEPTION 'Лимит должен быть от 1 до 1000';
    END IF;
    RETURN QUERY
    SELECT m.measurement_id, m.node_id, m.parameter_id, m.measured_at, m.value, m.source
    FROM measurement m
    WHERE m.node_id=p_node_id AND m.parameter_id=p_parameter_id
      AND m.measured_at >= p_from AND m.measured_at < p_until
    ORDER BY m.measured_at DESC, m.measurement_id DESC
    LIMIT p_limit;
END;
$$;

-- Приём телеметрии. INSERT активирует trg_detect_repeated_deviation,
-- который при повторных отклонениях регистрирует инцидент и связывает измерения.
CREATE OR REPLACE FUNCTION record_telemetry(
    p_node_id BIGINT, p_parameter_id BIGINT, p_value NUMERIC(16,5),
    p_measured_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
)
RETURNS BIGINT
LANGUAGE plpgsql AS $$
DECLARE v_measurement_id BIGINT;
BEGIN
    INSERT INTO measurement(node_id, parameter_id, measured_at, value, source)
    VALUES (p_node_id, p_parameter_id, COALESCE(p_measured_at, CURRENT_TIMESTAMP), p_value, 'telemetry')
    RETURNING measurement_id INTO v_measurement_id;
    RETURN v_measurement_id;
END;
$$;

-- Очередь активных отклонений для use-case контроля параметров.
CREATE OR REPLACE FUNCTION get_active_incidents(p_node_id BIGINT DEFAULT NULL)
RETURNS TABLE (
    incident_id BIGINT, node_id BIGINT, incident_type VARCHAR(20),
    detected_at TIMESTAMPTZ, suspected_cause VARCHAR(20),
    status VARCHAR(20), description TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT i.incident_id, i.node_id, i.incident_type, i.detected_at,
           i.suspected_cause, i.status, i.description
    FROM incident i
    WHERE i.status IN ('open','investigating','in_repair','awaiting_check')
      AND (p_node_id IS NULL OR i.node_id=p_node_id)
    ORDER BY i.detected_at DESC
$$;

-- Очередь проверок оборудования/связи.
CREATE OR REPLACE FUNCTION get_inspection_tasks(p_status VARCHAR(20) DEFAULT NULL)
RETURNS TABLE (
    task_id BIGINT, incident_id BIGINT, node_id BIGINT, node_name VARCHAR(200),
    task_type VARCHAR(20), created_at TIMESTAMPTZ, result TEXT,
    status VARCHAR(20), assigned_to BIGINT
)
LANGUAGE sql STABLE AS $$
    SELECT t.task_id, t.incident_id, i.node_id, n.name, t.task_type,
           t.created_at, t.result, t.status, t.assigned_to
    FROM inspection_task t
    JOIN incident i ON i.incident_id=t.incident_id
    JOIN node n ON n.node_id=i.node_id
    WHERE p_status IS NULL OR t.status=p_status
    ORDER BY t.created_at DESC
$$;

-- Завершение осмотра с фиксацией результата и исполнителя.
CREATE OR REPLACE PROCEDURE complete_inspection_task(
    p_task_id BIGINT, p_completed_by BIGINT, p_result TEXT
)
LANGUAGE plpgsql AS $$
DECLARE v_role VARCHAR(20); v_status VARCHAR(20);
BEGIN
    IF p_result IS NULL OR length(trim(p_result))=0 THEN
        RAISE EXCEPTION 'Необходимо указать результат проверки';
    END IF;
    SELECT u.role INTO v_role FROM app_user u
    WHERE u.user_id=p_completed_by AND u.is_active=TRUE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Активный исполнитель не найден'; END IF;
    IF v_role NOT IN ('maintenance','operator','node_chief','administrator') THEN
        RAISE EXCEPTION 'Пользователь не может завершить проверку';
    END IF;
    SELECT t.status INTO v_status FROM inspection_task t
    WHERE t.task_id=p_task_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Задание на проверку не найдено'; END IF;
    IF v_status NOT IN ('new','assigned','in_progress') THEN
        RAISE EXCEPTION 'Нельзя завершить задание со статусом %', v_status;
    END IF;
    UPDATE inspection_task
       SET status='completed', result=trim(p_result), assigned_to=p_completed_by
     WHERE task_id=p_task_id;
END;
$$;

-- Доступные ремонтные бригады для выбора начальником узла.
CREATE OR REPLACE FUNCTION get_available_repair_teams()
RETURNS TABLE (team_id BIGINT, name VARCHAR(160), status VARCHAR(15))
LANGUAGE sql STABLE AS $$
    SELECT rt.team_id, rt.name, rt.status
    FROM repair_team rt
    WHERE rt.status='available'
    ORDER BY rt.name
$$;

-- Создание заявки на ремонт перед назначением бригады.
CREATE OR REPLACE FUNCTION create_repair_order(
    p_fault_id BIGINT, p_team_id BIGINT, p_assigned_by BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql AS $$
DECLARE v_role VARCHAR(20); v_order_id BIGINT;
BEGIN
    SELECT u.role INTO v_role FROM app_user u
    WHERE u.user_id=p_assigned_by AND u.is_active=TRUE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Активный назначающий пользователь не найден'; END IF;
    IF v_role NOT IN ('node_chief','dispatcher','administrator') THEN
        RAISE EXCEPTION 'Недостаточно прав для создания заявки на ремонт';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM fault f WHERE f.fault_id=p_fault_id) THEN
        RAISE EXCEPTION 'Неисправность не найдена';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM repair_team rt
                   WHERE rt.team_id=p_team_id AND rt.status='available') THEN
        RAISE EXCEPTION 'Ремонтная бригада не найдена или недоступна';
    END IF;
    INSERT INTO repair_order(fault_id, team_id, assigned_by, status)
    VALUES (p_fault_id, p_team_id, p_assigned_by, 'created')
    RETURNING repair_order_id INTO v_order_id;
    RETURN v_order_id;
END;
$$;

-- Заявки на ремонт для начальника узла/бригады.
CREATE OR REPLACE FUNCTION get_repair_orders(p_team_id BIGINT DEFAULT NULL)
RETURNS TABLE (
    repair_order_id BIGINT, fault_id BIGINT, incident_id BIGINT, node_id BIGINT,
    node_name VARCHAR(200), team_id BIGINT, team_name VARCHAR(160), assigned_by BIGINT,
    status VARCHAR(20), created_at TIMESTAMPTZ, closed_at TIMESTAMPTZ, work_report TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT ro.repair_order_id, ro.fault_id, f.incident_id, i.node_id, n.name,
           ro.team_id, rt.name, ro.assigned_by, ro.status, ro.created_at,
           ro.closed_at, ro.work_report
    FROM repair_order ro
    JOIN fault f ON f.fault_id=ro.fault_id
    JOIN incident i ON i.incident_id=f.incident_id
    JOIN node n ON n.node_id=i.node_id
    JOIN repair_team rt ON rt.team_id=ro.team_id
    WHERE p_team_id IS NULL OR ro.team_id=p_team_id
    ORDER BY ro.created_at DESC
$$;

-- Фиксация решения диспетчера/начальника узла.
CREATE OR REPLACE PROCEDURE record_dispatcher_decision(
    p_incident_id BIGINT, p_variant_id BIGINT, p_user_id BIGINT,
    p_decision_type VARCHAR(30), p_description TEXT
)
LANGUAGE plpgsql AS $$
DECLARE v_role VARCHAR(20);
BEGIN
    IF p_decision_type NOT IN ('select_variant','shutdown_node','restore_node','reject_variant','other') THEN
        RAISE EXCEPTION 'Неизвестный тип решения';
    END IF;
    SELECT u.role INTO v_role FROM app_user u
    WHERE u.user_id=p_user_id AND u.is_active=TRUE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Активный пользователь не найден'; END IF;
    IF v_role NOT IN ('dispatcher','node_chief','administrator') THEN
        RAISE EXCEPTION 'Пользователь не может принимать это решение';
    END IF;
    IF p_variant_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM redistribution_variant rv
        WHERE rv.variant_id=p_variant_id AND rv.incident_id=p_incident_id
    ) THEN
        RAISE EXCEPTION 'Вариант перераспределения не относится к указанному инциденту';
    END IF;
    INSERT INTO dispatcher_decision(incident_id, variant_id, user_id, decision_type, description)
    VALUES (p_incident_id, p_variant_id, p_user_id, p_decision_type, COALESCE(p_description,''));
END;
$$;

-- Уведомления диспетчера/оператора.
CREATE OR REPLACE FUNCTION get_user_notifications(p_user_id BIGINT, p_unread_only BOOLEAN DEFAULT FALSE)
RETURNS TABLE (
    notification_id BIGINT, incident_id BIGINT, notification_type VARCHAR(30),
    message TEXT, created_at TIMESTAMPTZ, is_read BOOLEAN
)
LANGUAGE sql STABLE AS $$
    SELECT n.notification_id, n.incident_id, n.notification_type,
           n.message, n.created_at, n.is_read
    FROM notification n
    WHERE n.user_id=p_user_id AND (NOT p_unread_only OR NOT n.is_read)
    ORDER BY n.created_at DESC
$$;

COMMIT;
