BEGIN;

DROP INDEX IF EXISTS idx_node_registry_type_status_name;
ANALYZE node;

EXPLAIN (ANALYZE, BUFFERS)
SELECT node_id, name, node_type, nominal_power_mw,
       allowed_load_mw, status, location
FROM node
WHERE node_type='substation' AND status='in_service'
ORDER BY name;

CREATE INDEX idx_node_registry_type_status_name
    ON node (node_type, status, name);
ANALYZE node;

EXPLAIN (ANALYZE, BUFFERS)
SELECT node_id, name, node_type, nominal_power_mw,
       allowed_load_mw, status, location
FROM node
WHERE node_type='substation' AND status='in_service'
ORDER BY name;

SET enable_seqscan=OFF;
EXPLAIN (ANALYZE, BUFFERS)
SELECT node_id, name, node_type, nominal_power_mw,
       allowed_load_mw, status, location
FROM node
WHERE node_type='substation' AND status='in_service'
ORDER BY name;
RESET enable_seqscan;

-- Список справочника с необязательными фильтрами.
CREATE OR REPLACE FUNCTION get_node_registry(
    p_node_type VARCHAR(20) DEFAULT NULL,
    p_status VARCHAR(20) DEFAULT NULL
)
RETURNS TABLE (
    node_id BIGINT, name VARCHAR(200), node_type VARCHAR(20),
    nominal_power_mw NUMERIC(12,3), allowed_load_mw NUMERIC(12,3),
    status VARCHAR(20), location TEXT
)
LANGUAGE sql STABLE AS $$
    SELECT n.node_id, n.name, n.node_type, n.nominal_power_mw,
           n.allowed_load_mw, n.status, n.location
    FROM node n
    WHERE (p_node_type IS NULL OR n.node_type=p_node_type)
      AND (p_status IS NULL OR n.status=p_status)
    ORDER BY n.name
$$;

CREATE OR REPLACE FUNCTION save_node_configuration(
    p_node_id BIGINT,
    p_admin_id BIGINT,
    p_name VARCHAR(200),
    p_node_type VARCHAR(20),
    p_nominal_power_mw NUMERIC(12,3),
    p_allowed_load_mw NUMERIC(12,3),
    p_status VARCHAR(20),
    p_location TEXT,
    p_lines JSONB,
    p_setpoints JSONB
)
RETURNS BIGINT
LANGUAGE plpgsql AS $$
DECLARE
    v_role VARCHAR(20);
    v_node_id BIGINT;
    v_line RECORD;
    v_line_id BIGINT;
    v_action VARCHAR(100);
BEGIN
    SELECT u.role INTO v_role FROM app_user u
    WHERE u.user_id=p_admin_id AND u.is_active=TRUE;
    IF NOT FOUND OR v_role<>'administrator' THEN
        RAISE EXCEPTION 'Изменять справочник может только активный администратор';
    END IF;
    IF COALESCE(jsonb_typeof(p_lines),'null')<>'array'
       OR COALESCE(jsonb_typeof(p_setpoints),'null')<>'array' THEN
        RAISE EXCEPTION 'Связи и уставки должны быть JSON-массивами';
    END IF;
    IF jsonb_array_length(p_setpoints)=0 THEN
        RAISE EXCEPTION 'Для узла должна быть задана хотя бы одна уставка';
    END IF;
    IF p_name IS NULL OR length(trim(p_name))=0
       OR p_location IS NULL OR length(trim(p_location))=0 THEN
        RAISE EXCEPTION 'Необходимо указать название и местоположение узла';
    END IF;

    IF p_node_id IS NULL THEN
        INSERT INTO node(name,node_type,nominal_power_mw,allowed_load_mw,status,location)
        VALUES(p_name,p_node_type,p_nominal_power_mw,p_allowed_load_mw,p_status,p_location)
        RETURNING node.node_id INTO v_node_id;
        v_action := 'node_created';
    ELSE
        UPDATE node
           SET name=p_name, node_type=p_node_type,
               nominal_power_mw=p_nominal_power_mw,
               allowed_load_mw=p_allowed_load_mw,
               status=p_status, location=p_location
         WHERE node.node_id=p_node_id
         RETURNING node.node_id INTO v_node_id;
        IF NOT FOUND THEN RAISE EXCEPTION 'Узел % не найден', p_node_id; END IF;
        v_action := 'node_updated';
    END IF;

    -- Upsert линий как неориентированных связей
    FOR v_line IN
        SELECT x.peer_node_id, x.capacity_mw, x.length_km,
               COALESCE(x.status,'connected') AS status
        FROM jsonb_to_recordset(p_lines) AS x(
            peer_node_id BIGINT, capacity_mw NUMERIC(12,3),
            length_km NUMERIC(10,3), status VARCHAR(12)
        )
    LOOP
        IF v_line.peer_node_id IS NULL OR v_line.peer_node_id=v_node_id THEN
            RAISE EXCEPTION 'Связь должна указывать на другой существующий узел';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM node n WHERE n.node_id=v_line.peer_node_id) THEN
            RAISE EXCEPTION 'Соседний узел % не найден', v_line.peer_node_id;
        END IF;
        v_line_id := NULL;
        SELECT l.line_id INTO v_line_id FROM transmission_line l
        WHERE (l.start_node_id=v_node_id AND l.end_node_id=v_line.peer_node_id)
           OR (l.start_node_id=v_line.peer_node_id AND l.end_node_id=v_node_id)
        LIMIT 1 FOR UPDATE;
        IF v_line_id IS NULL THEN
            INSERT INTO transmission_line(start_node_id,end_node_id,capacity_mw,length_km,status)
            VALUES(LEAST(v_node_id,v_line.peer_node_id),GREATEST(v_node_id,v_line.peer_node_id),
                   v_line.capacity_mw,v_line.length_km,v_line.status);
        ELSE
            UPDATE transmission_line
               SET capacity_mw=v_line.capacity_mw,length_km=v_line.length_km,status=v_line.status
             WHERE line_id=v_line_id;
        END IF;
    END LOOP;

    -- Upsert уставок; ограничения таблицы и trg_validate_setpoint проверят границы.
    INSERT INTO setpoint(node_id,parameter_id,lower_bound,upper_bound,
                         allowed_tolerance,repeat_threshold,time_window)
    SELECT v_node_id, x.parameter_id, x.lower_bound, x.upper_bound,
           COALESCE(x.allowed_tolerance,0), COALESCE(x.repeat_threshold,3),
           COALESCE(x.time_window,INTERVAL '10 minutes')
    FROM jsonb_to_recordset(p_setpoints) AS x(
        parameter_id BIGINT, lower_bound NUMERIC(16,5), upper_bound NUMERIC(16,5),
        allowed_tolerance NUMERIC(16,5), repeat_threshold INTEGER, time_window INTERVAL
    )
    ON CONFLICT (node_id,parameter_id) DO UPDATE
       SET lower_bound=EXCLUDED.lower_bound,
           upper_bound=EXCLUDED.upper_bound,
           allowed_tolerance=EXCLUDED.allowed_tolerance,
           repeat_threshold=EXCLUDED.repeat_threshold,
           time_window=EXCLUDED.time_window;

    INSERT INTO audit_log(user_id,action,object_type,object_id)
    VALUES(p_admin_id,v_action,'node',v_node_id);

    RETURN v_node_id;
END;
$$;

COMMIT;
