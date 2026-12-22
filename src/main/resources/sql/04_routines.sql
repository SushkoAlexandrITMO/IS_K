
BEGIN;

-- Шо по узлу и какие последние сведения датчиков
CREATE OR REPLACE FUNCTION get_node_status(p_node_id BIGINT)
    RETURNS TABLE (
                      node_id BIGINT, node_name VARCHAR(200), node_status VARCHAR(20),
                      parameter_id BIGINT, parameter_name VARCHAR(120), parameter_unit VARCHAR(20),
                      measured_at TIMESTAMPTZ, measured_value NUMERIC(16,5),
                      lower_bound NUMERIC(16,5), upper_bound NUMERIC(16,5),
                      allowed_tolerance NUMERIC(16,5), is_within_setpoint BOOLEAN,
                      active_incidents BIGINT
                  )
    LANGUAGE plpgsql STABLE AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM node n WHERE n.node_id = p_node_id) THEN
        RAISE EXCEPTION 'Узел с ID % не найден', p_node_id;
    END IF;

    RETURN QUERY
        SELECT n.node_id, n.name, n.status, p.parameter_id, p.name, p.unit,
               lm.measured_at, lm.value, s.lower_bound, s.upper_bound,
               s.allowed_tolerance,
               CASE WHEN lm.measurement_id IS NULL THEN NULL
                    ELSE (s.lower_bound IS NULL OR lm.value >= s.lower_bound - s.allowed_tolerance)
                        AND (s.upper_bound IS NULL OR lm.value <= s.upper_bound + s.allowed_tolerance)
                   END,
               (SELECT COUNT(*) FROM incident i WHERE i.node_id=n.node_id
                                                  AND i.status IN ('open','investigating','in_repair','awaiting_check'))
        FROM node n
                 JOIN setpoint s ON s.node_id=n.node_id
                 JOIN parameter p ON p.parameter_id=s.parameter_id
                 LEFT JOIN LATERAL (
            SELECT m.measurement_id,m.measured_at,m.value FROM measurement m
            WHERE m.node_id=n.node_id AND m.parameter_id=p.parameter_id
            ORDER BY m.measured_at DESC,m.measurement_id DESC LIMIT 1
            ) lm ON TRUE
        WHERE n.node_id=p_node_id
        ORDER BY p.name;
END;
$$;

-- Корректировка данных (кто, что и почему)
CREATE OR REPLACE PROCEDURE correct_node_data(
    p_node_id BIGINT, p_parameter_id BIGINT, p_corrected_value NUMERIC(16,5),
    p_reason TEXT, p_changed_by BIGINT,
    p_valid_from TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    p_valid_until TIMESTAMPTZ DEFAULT NULL
)
    LANGUAGE plpgsql AS $$
DECLARE v_role VARCHAR(20);
BEGIN
    IF p_reason IS NULL OR length(trim(p_reason))=0 THEN
        RAISE EXCEPTION 'Необходимо указать причину корректировки';
    END IF;
    IF p_valid_until IS NOT NULL AND p_valid_until<=p_valid_from THEN
        RAISE EXCEPTION 'Окончание корректировки должно быть позже начала';
    END IF;

    SELECT u.role INTO v_role FROM app_user u
    WHERE u.user_id=p_changed_by AND u.is_active=TRUE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Активный пользователь не найден'; END IF;
    IF v_role NOT IN ('operator','node_chief','dispatcher','administrator') THEN
        RAISE EXCEPTION 'У пользователя нет права корректировать данные';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM node WHERE node_id=p_node_id) THEN
        RAISE EXCEPTION 'Узел не найден';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM parameter WHERE parameter_id=p_parameter_id) THEN
        RAISE EXCEPTION 'Параметр не найден';
    END IF;

    INSERT INTO data_correction(node_id,parameter_id,corrected_value,reason,
                                valid_from,valid_until,changed_by)
    VALUES(p_node_id,p_parameter_id,p_corrected_value,trim(p_reason),
           p_valid_from,p_valid_until,p_changed_by);
END;
$$;

-- Задаём задание для работников
CREATE OR REPLACE PROCEDURE create_inspection_task(
    p_incident_id BIGINT, p_task_type VARCHAR(20), p_assigned_to BIGINT DEFAULT NULL
)
    LANGUAGE plpgsql AS $$
DECLARE v_incident_status VARCHAR(20); v_role VARCHAR(20);
BEGIN
    IF p_task_type NOT IN ('equipment','communication') THEN
        RAISE EXCEPTION 'Тип задания должен быть equipment или communication';
    END IF;
    SELECT i.status INTO v_incident_status FROM incident i
    WHERE i.incident_id=p_incident_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Инцидент не найден'; END IF;
    IF v_incident_status IN ('resolved','closed') THEN
        RAISE EXCEPTION 'Нельзя создать задание для закрытого инцидента';
    END IF;

    IF p_assigned_to IS NOT NULL THEN
        SELECT u.role INTO v_role FROM app_user u
        WHERE u.user_id=p_assigned_to AND u.is_active=TRUE;
        IF NOT FOUND THEN RAISE EXCEPTION 'Исполнитель не найден или неактивен'; END IF;
        IF v_role NOT IN ('maintenance','operator','node_chief','administrator') THEN
            RAISE EXCEPTION 'Пользователь не может выполнять проверку';
        END IF;
    END IF;

    INSERT INTO inspection_task(incident_id,assigned_to,task_type,status)
    VALUES(p_incident_id,p_assigned_to,p_task_type,
           CASE WHEN p_assigned_to IS NULL THEN 'new' ELSE 'assigned' END);
END;
$$;

-- Направляем ремонтную бригаду
CREATE OR REPLACE PROCEDURE assign_repair_team(
    p_repair_order_id BIGINT, p_team_id BIGINT, p_assigned_by BIGINT
)
    LANGUAGE plpgsql AS $$
DECLARE v_order_status VARCHAR(20); v_team_status VARCHAR(15); v_role VARCHAR(20);
BEGIN
    SELECT ro.status INTO v_order_status FROM repair_order ro
    WHERE ro.repair_order_id=p_repair_order_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Заявка на ремонт не найдена'; END IF;
    IF v_order_status NOT IN ('created','assigned') THEN
        RAISE EXCEPTION 'Нельзя назначить бригаду для заявки со статусом %',v_order_status;
    END IF;

    SELECT rt.status INTO v_team_status FROM repair_team rt
    WHERE rt.team_id=p_team_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Ремонтная бригада не найдена'; END IF;
    IF v_team_status<>'available' THEN RAISE EXCEPTION 'Бригада недоступна'; END IF;

    SELECT u.role INTO v_role FROM app_user u
    WHERE u.user_id=p_assigned_by AND u.is_active=TRUE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Назначающий пользователь не найден или неактивен'; END IF;
    IF v_role NOT IN ('node_chief','dispatcher','administrator') THEN
        RAISE EXCEPTION 'Недостаточно прав для назначения бригады';
    END IF;

    UPDATE repair_order SET team_id=p_team_id,assigned_by=p_assigned_by,status='assigned'
    WHERE repair_order_id=p_repair_order_id;
    UPDATE repair_team SET status='dispatched' WHERE team_id=p_team_id;
END;
$$;

-- Всё починили
CREATE OR REPLACE PROCEDURE complete_repair_order(
    p_repair_order_id BIGINT, p_work_report TEXT
)
    LANGUAGE plpgsql AS $$
DECLARE v_team_id BIGINT; v_status VARCHAR(20);
BEGIN
    IF p_work_report IS NULL OR length(trim(p_work_report))=0 THEN
        RAISE EXCEPTION 'Необходимо указать результат ремонта';
    END IF;
    SELECT ro.team_id,ro.status INTO v_team_id,v_status
    FROM repair_order ro WHERE ro.repair_order_id=p_repair_order_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Заявка на ремонт не найдена'; END IF;
    IF v_status NOT IN ('assigned','in_progress') THEN
        RAISE EXCEPTION 'Завершить можно только назначенную или выполняемую заявку';
    END IF;

    UPDATE repair_order SET status='completed',work_report=trim(p_work_report)
    WHERE repair_order_id=p_repair_order_id;

    IF v_team_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM repair_order ro
        WHERE ro.team_id=v_team_id AND ro.repair_order_id<>p_repair_order_id
          AND ro.status IN ('assigned','in_progress')
    ) THEN
        UPDATE repair_team SET status='available' WHERE team_id=v_team_id;
    END IF;
END;
$$;

-- Вывод узла
CREATE OR REPLACE PROCEDURE register_outage(
    p_node_id BIGINT, p_outage_type VARCHAR(12),
    p_affected_part TEXT DEFAULT NULL, p_incident_id BIGINT DEFAULT NULL
)
    LANGUAGE plpgsql AS $$
DECLARE v_node_status VARCHAR(20);
BEGIN
    IF p_outage_type NOT IN ('full','partial') THEN
        RAISE EXCEPTION 'Тип вывода должен быть full или partial';
    END IF;
    IF p_outage_type='partial' AND NULLIF(trim(p_affected_part),'') IS NULL THEN
        RAISE EXCEPTION 'Для частичного вывода укажите отключаемую часть';
    END IF;

    SELECT n.status INTO v_node_status FROM node n
    WHERE n.node_id=p_node_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Узел не найден'; END IF;
    IF v_node_status='no_connection' THEN
        RAISE EXCEPTION 'Нельзя зарегистрировать вывод узла без связи';
    END IF;
    IF p_incident_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM incident i WHERE i.incident_id=p_incident_id AND i.node_id=p_node_id
    ) THEN
        RAISE EXCEPTION 'Инцидент не относится к указанному узлу';
    END IF;

    INSERT INTO outage(node_id,incident_id,outage_type,affected_part,started_at,status)
    VALUES(p_node_id,p_incident_id,p_outage_type,p_affected_part,CURRENT_TIMESTAMP,'active');
    UPDATE node SET status=CASE WHEN p_outage_type='full'
                                    THEN 'out_of_service' ELSE 'partially_out' END
    WHERE node_id=p_node_id;
END;
$$;

-- Подтверждение восстановления режима.
-- Проверяются последние измерения по всем уставкам узла.
CREATE OR REPLACE PROCEDURE confirm_node_restoration(p_node_id BIGINT)
    LANGUAGE plpgsql AS $$
DECLARE v_count BIGINT;
BEGIN
    PERFORM 1 FROM node WHERE node_id=p_node_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Узел не найден'; END IF;

    SELECT COUNT(*) INTO v_count FROM setpoint WHERE node_id=p_node_id;
    IF v_count=0 THEN
        RAISE EXCEPTION 'Для узла не заданы уставки; восстановление не подтверждено';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM setpoint s
                 LEFT JOIN LATERAL (
            SELECT m.value FROM measurement m
            WHERE m.node_id=s.node_id AND m.parameter_id=s.parameter_id
            ORDER BY m.measured_at DESC,m.measurement_id DESC LIMIT 1
            ) lm ON TRUE
        WHERE s.node_id=p_node_id
          AND (lm.value IS NULL
            OR (s.lower_bound IS NOT NULL AND lm.value<s.lower_bound-s.allowed_tolerance)
            OR (s.upper_bound IS NOT NULL AND lm.value>s.upper_bound+s.allowed_tolerance))
    ) THEN
        RAISE EXCEPTION 'Есть отсутствующие или выходящие за уставки измерения';
    END IF;

    UPDATE outage SET status='completed',ended_at=CURRENT_TIMESTAMP
    WHERE node_id=p_node_id AND status='active';
    UPDATE node SET status='in_service' WHERE node_id=p_node_id;
    UPDATE incident SET status='resolved'
    WHERE node_id=p_node_id
      AND status IN ('open','investigating','in_repair','awaiting_check');
END;
$$;

COMMIT;
