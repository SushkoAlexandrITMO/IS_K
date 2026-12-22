BEGIN;

INSERT INTO node(node_id, name, node_type, nominal_power_mw, allowed_load_mw, status, location) VALUES
(1, 'Подстанция Северная', 'substation', 120, 100, 'in_service', 'Северный район'),
(2, 'Подстанция Центральная', 'substation', 150, 125, 'in_service', 'Центральный район'),
(3, 'Электростанция Восточная', 'power_plant', 300, 260, 'in_service', 'Восточный район'),
(4, 'Накопитель Южный', 'storage', 80, 60, 'in_service', 'Южный район');

INSERT INTO transmission_line(line_id, start_node_id, end_node_id, capacity_mw, length_km, status) VALUES
(1, 1, 2, 90, 14.5, 'connected'),
(2, 2, 3, 140, 28.2, 'connected'),
(3, 1, 4, 50, 19.0, 'connected');

INSERT INTO parameter(parameter_id, code, name, unit) VALUES
(1, 'VOLTAGE', 'Напряжение', 'кВ'),
(2, 'FREQUENCY', 'Частота', 'Гц'),
(3, 'ACTIVE_POWER', 'Активная мощность', 'МВт'),
(4, 'EQUIPMENT_TEMP', 'Температура оборудования', '°C'),
(5, 'BATTERY_CHARGE', 'Заряд накопителя', '%');

INSERT INTO app_user(user_id, login, password_hash, full_name, role, is_active) VALUES
(1, 'dispatcher1', 'DEMO_HASH_CHANGE_ME', 'Иванов Иван Иванович', 'dispatcher', TRUE),
(2, 'operator1', 'DEMO_HASH_CHANGE_ME', 'Петров Пётр Петрович', 'operator', TRUE),
(3, 'chief1', 'DEMO_HASH_CHANGE_ME', 'Сидоров Сергей Сергеевич', 'node_chief', TRUE),
(4, 'maintenance1', 'DEMO_HASH_CHANGE_ME', 'Кузнецов Алексей Алексеевич', 'maintenance', TRUE),
(5, 'admin1', 'DEMO_HASH_CHANGE_ME', 'Смирнова Анна Олеговна', 'administrator', TRUE),
(6, 'repair1', 'DEMO_HASH_CHANGE_ME', 'Орлов Дмитрий Николаевич', 'repair_team', TRUE);

INSERT INTO setpoint(setpoint_id, node_id, parameter_id, lower_bound, upper_bound, allowed_tolerance, repeat_threshold, time_window) VALUES
(1, 1, 1, 10.0, 11.0, 0.1, 3, INTERVAL '10 minutes'),
(2, 1, 2, 49.8, 50.2, 0.05, 3, INTERVAL '10 minutes'),
(3, 1, 3, 0, 100, 2, 3, INTERVAL '10 minutes'),
(4, 1, 4, NULL, 85, 2, 3, INTERVAL '10 minutes'),
(5, 4, 5, 10, 100, 0, 3, INTERVAL '10 minutes');

INSERT INTO repair_team(team_id, name, status) VALUES
(1, 'Бригада диагностики № 1', 'available'),
(2, 'Аварийная бригада № 2', 'available');

INSERT INTO repair_team_member(team_id, user_id) VALUES (1,6);

INSERT INTO user_node(user_id, node_id) VALUES
(1,1), (1,2), (2,1), (3,1), (4,1);

INSERT INTO measurement(measurement_id, node_id, parameter_id, measured_at, value, source) VALUES
(1, 1, 1, CURRENT_TIMESTAMP - INTERVAL '4 minutes', 10.5, 'telemetry'),
(2, 1, 2, CURRENT_TIMESTAMP - INTERVAL '3 minutes', 50.0, 'telemetry'),
(3, 1, 3, CURRENT_TIMESTAMP - INTERVAL '2 minutes', 88.0, 'telemetry'),
(4, 2, 3, CURRENT_TIMESTAMP - INTERVAL '1 minute', 110.0, 'telemetry'),
(5, 4, 5, CURRENT_TIMESTAMP, 76.0, 'telemetry');

INSERT INTO incident(incident_id, node_id, incident_type, detected_at, suspected_cause, status, description) VALUES
(1, 1, 'deviation', CURRENT_TIMESTAMP - INTERVAL '15 minutes', 'node', 'investigating', 'Тестовый инцидент: отклонение параметра'),
(2, 2, 'overload', CURRENT_TIMESTAMP - INTERVAL '5 minutes', 'node', 'open', 'Тестовый инцидент: повышенная нагрузка');

INSERT INTO incident_measurement(incident_id, measurement_id) VALUES (1,1), (2,4);

INSERT INTO fault(fault_id, incident_id, fault_description, detected_at, diagnostic_result) VALUES
(1, 1, 'Подозрение на неисправность датчика напряжения', CURRENT_TIMESTAMP - INTERVAL '12 minutes', NULL);

INSERT INTO inspection_task(task_id, incident_id, assigned_to, task_type, created_at, status) VALUES
(1, 1, 4, 'equipment', CURRENT_TIMESTAMP - INTERVAL '10 minutes', 'assigned');

INSERT INTO repair_order(repair_order_id, fault_id, team_id, assigned_by, status, created_at, work_report) VALUES
(1, 1, 1, 3, 'assigned', CURRENT_TIMESTAMP - INTERVAL '8 minutes', NULL);

INSERT INTO redistribution_variant(variant_id, incident_id, calculated_at, expected_result, status) VALUES
(1, 2, CURRENT_TIMESTAMP - INTERVAL '3 minutes', 'Снизить нагрузку на Центральной подстанции за счёт соседних узлов', 'proposed');

INSERT INTO variant_node(variant_id, node_id, required_power_change_mw, operator_confirmation) VALUES
(1, 2, -15, 'pending'),
(1, 1, 10, 'pending'),
(1, 3, 5, 'pending');

INSERT INTO notification(notification_id, user_id, incident_id, notification_type, message, is_read) VALUES
(1, 1, 1, 'incident', 'Обнаружено отклонение параметра на узле «Подстанция Северная»', FALSE),
(2, 1, 2, 'overload', 'Обнаружена перегрузка узла «Подстанция Центральная»', FALSE);

INSERT INTO dispatcher_decision(decision_id, incident_id, variant_id, user_id, decision_type, description) VALUES
(1, 2, 1, 1, 'other', 'Тестовая запись решения до выбора варианта');

INSERT INTO audit_log(user_id, action, object_type, object_id) VALUES
(1, 'seed_data_loaded', 'database', NULL);

SELECT setval(pg_get_serial_sequence('node','node_id'), (SELECT max(node_id) FROM node));
SELECT setval(pg_get_serial_sequence('transmission_line','line_id'), (SELECT max(line_id) FROM transmission_line));
SELECT setval(pg_get_serial_sequence('parameter','parameter_id'), (SELECT max(parameter_id) FROM parameter));
SELECT setval(pg_get_serial_sequence('app_user','user_id'), (SELECT max(user_id) FROM app_user));
SELECT setval(pg_get_serial_sequence('setpoint','setpoint_id'), (SELECT max(setpoint_id) FROM setpoint));
SELECT setval(pg_get_serial_sequence('measurement','measurement_id'), (SELECT max(measurement_id) FROM measurement));
SELECT setval(pg_get_serial_sequence('incident','incident_id'), (SELECT max(incident_id) FROM incident));
SELECT setval(pg_get_serial_sequence('fault','fault_id'), (SELECT max(fault_id) FROM fault));
SELECT setval(pg_get_serial_sequence('inspection_task','task_id'), (SELECT max(task_id) FROM inspection_task));
SELECT setval(pg_get_serial_sequence('repair_team','team_id'), (SELECT max(team_id) FROM repair_team));
SELECT setval(pg_get_serial_sequence('repair_order','repair_order_id'), (SELECT max(repair_order_id) FROM repair_order));
SELECT setval(pg_get_serial_sequence('redistribution_variant','variant_id'), (SELECT max(variant_id) FROM redistribution_variant));
SELECT setval(pg_get_serial_sequence('notification','notification_id'), (SELECT max(notification_id) FROM notification));
SELECT setval(pg_get_serial_sequence('dispatcher_decision','decision_id'), (SELECT max(decision_id) FROM dispatcher_decision));

COMMIT;
