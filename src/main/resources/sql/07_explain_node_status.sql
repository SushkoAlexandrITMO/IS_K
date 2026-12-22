-- Use-case: «Просмотр состояния узлов» / функция get_node_status().
-- Поиск последних измерений параметра выбранного узла.
-- Запускать после 02_schema.sql и 05_seed.sql.

-- 1. Удаляем индекс, работу которого проверяем.
DROP INDEX IF EXISTS idx_measurement_node_parameter_time;
ANALYZE measurement;

-- 2. План и фактическое время без целевого индекса.
EXPLAIN (ANALYZE, BUFFERS)
SELECT measurement_id, measured_at, value
FROM measurement
WHERE node_id = 1
  AND parameter_id = 1
ORDER BY measured_at DESC, measurement_id DESC
LIMIT 1;

-- 3. Индекс ускоряет поиск последних показаний для пары узел/параметр.
CREATE INDEX idx_measurement_node_parameter_time
    ON measurement (node_id, parameter_id, measured_at DESC);
ANALYZE measurement;

-- 4. Обычный план после создания индекса.
EXPLAIN (ANALYZE, BUFFERS)
SELECT measurement_id, measured_at, value
FROM measurement
WHERE node_id = 1
  AND parameter_id = 1
ORDER BY measured_at DESC, measurement_id DESC
LIMIT 1;

-- На маленькой таблице планировщик может выбрать Seq Scan. Следующий
-- диагностический прогон показывает доступный индексный план; настройка
-- действует только до RESET и не предназначена для постоянного использования.
SET enable_seqscan = OFF;
EXPLAIN (ANALYZE, BUFFERS)
SELECT measurement_id, measured_at, value
FROM measurement
WHERE node_id = 1
  AND parameter_id = 1
ORDER BY measured_at DESC, measurement_id DESC
LIMIT 1;
RESET enable_seqscan;
