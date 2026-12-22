-- ============================================================
-- 06_test_data_and_indexes.sql
-- 200 тестовых измерений + проверка индексов PostgreSQL
-- Предполагается, что schema, seed и indexes уже выполнены.
-- Исходные записи не удаляются и не изменяются.
-- ============================================================

BEGIN;

-- Добавляем ровно 200 измерений: по 40 для пяти комбинаций
-- узел/параметр, для которых в seed заданы уставки.
-- Даты отнесены примерно на 200 дней назад, чтобы:
-- 1) не смешивать тестовые измерения с текущей телеметрией;
-- 2) не запускать порог повторных отклонений в актуальном окне;
-- 3) можно было однозначно найти и удалить тестовый набор.
-- Значения находятся внутри допустимых диапазонов.

INSERT INTO measurement (node_id, parameter_id, measured_at, value, source)
SELECT
    CASE ((g.n - 1) % 5)
        WHEN 0 THEN 1
        WHEN 1 THEN 1
        WHEN 2 THEN 1
        WHEN 3 THEN 1
        ELSE 4
    END AS node_id,
    CASE ((g.n - 1) % 5)
        WHEN 0 THEN 1  -- напряжение: 10.2..10.8
        WHEN 1 THEN 2  -- частота: 49.9..50.1
        WHEN 2 THEN 3  -- активная мощность: 70..90
        WHEN 3 THEN 4  -- температура: 60..75
        ELSE 5         -- заряд накопителя: 40..90
    END AS parameter_id,
    CURRENT_TIMESTAMP - INTERVAL '200 days' + g.n * INTERVAL '1 second' AS measured_at,
    CASE ((g.n - 1) % 5)
        WHEN 0 THEN (10.2 + (g.n % 7) * 0.1)::NUMERIC(16,5)
        WHEN 1 THEN (49.9 + (g.n % 3) * 0.1)::NUMERIC(16,5)
        WHEN 2 THEN (70.0 + (g.n % 21))::NUMERIC(16,5)
        WHEN 3 THEN (60.0 + (g.n % 16))::NUMERIC(16,5)
        ELSE (40.0 + (g.n % 51))::NUMERIC(16,5)
    END AS value,
    'manual' AS source
FROM generate_series(1, 200) AS g(n);

COMMIT;

-- Обновляем статистику, чтобы планировщик мог оценить распределение строк.
ANALYZE measurement;
ANALYZE incident;
ANALYZE notification;
ANALYZE audit_log;

-- ============================================================
-- 1. Естественный план запроса по узлу, параметру и времени.
-- Проверяет idx_measurement_node_parameter_time.
-- ============================================================
EXPLAIN (ANALYZE, BUFFERS)
SELECT measurement_id, measured_at, value
FROM measurement
WHERE node_id = 1
  AND parameter_id = 1
  AND measured_at >= CURRENT_TIMESTAMP - INTERVAL '200 days'
  AND measured_at <  CURRENT_TIMESTAMP - INTERVAL '199 days'
ORDER BY measured_at DESC
LIMIT 10;

-- ============================================================
-- 2. Поиск измерений по времени.
-- Проверяет idx_measurement_time.
-- ============================================================
EXPLAIN (ANALYZE, BUFFERS)
SELECT measurement_id, node_id, parameter_id, value
FROM measurement
WHERE measured_at >= CURRENT_TIMESTAMP - INTERVAL '200 days'
  AND measured_at <  CURRENT_TIMESTAMP - INTERVAL '199 days'
ORDER BY measured_at DESC
LIMIT 20;

-- ============================================================
-- 3. Поиск активных инцидентов узла.
-- Предикат запроса соответствует условию частичного индекса.
-- Проверяет idx_incident_open_by_node.
-- ============================================================
EXPLAIN (ANALYZE, BUFFERS)
SELECT incident_id, incident_type, detected_at, status
FROM incident
WHERE node_id = 1
  AND status IN ('open','investigating','in_repair','awaiting_check')
ORDER BY detected_at DESC;

-- ============================================================
-- 4. Поиск непрочитанных уведомлений пользователя.
-- Проверяет частичный индекс idx_notification_unread_user.
-- ============================================================
EXPLAIN (ANALYZE, BUFFERS)
SELECT notification_id, created_at, message
FROM notification
WHERE user_id = 1 AND is_read = FALSE
ORDER BY created_at DESC;

-- ============================================================
-- 5. Поиск записей журнала по объекту и времени.
-- Проверяет idx_audit_object_time.
-- ============================================================
EXPLAIN (ANALYZE, BUFFERS)
SELECT audit_id, action, occurred_at
FROM audit_log
WHERE object_type = 'database'
  AND object_id IS NULL
ORDER BY occurred_at DESC;

-- ============================================================
-- 6. Диагностическая демонстрация индексного плана.
-- ВНИМАНИЕ: отключение seqscan действует только в текущей сессии.
-- Это не рекомендация для постоянной настройки сервера.
-- ============================================================
SET enable_seqscan = OFF;

EXPLAIN (ANALYZE, BUFFERS)
SELECT measurement_id, measured_at, value
FROM measurement
WHERE node_id = 1
  AND parameter_id = 1
  AND measured_at >= CURRENT_TIMESTAMP - INTERVAL '200 days'
  AND measured_at <  CURRENT_TIMESTAMP - INTERVAL '199 days'
ORDER BY measured_at DESC
LIMIT 10;

RESET enable_seqscan;

-- ============================================================
-- 7. Посмотреть созданные индексы таблицы measurement.
-- ============================================================
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = current_schema()
  AND tablename = 'measurement'
ORDER BY indexname;

-- ============================================================
-- УДАЛЕНИЕ ТОЛЬКО ТЕСТОВОГО НАБОРА (при необходимости).
-- Раскомментируйте запрос и выполните отдельно после проверки.
-- ============================================================
-- DELETE FROM measurement
-- WHERE source = 'manual'
--   AND measured_at >= CURRENT_TIMESTAMP - INTERVAL '200 days'
--   AND measured_at <  CURRENT_TIMESTAMP - INTERVAL '199 days';
-- ANALYZE measurement;
