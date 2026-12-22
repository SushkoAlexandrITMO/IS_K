-- Use-case: «Проверка оборудования узла» обслуживающим персоналом.
-- Показывает назначенные задачи техосмотра в порядке создания.
-- Запускать после 02_schema.sql и 05_seed.sql.

-- 1. Удаляем индекс очереди задач по статусу и времени.
DROP INDEX IF EXISTS idx_task_status_created;
ANALYZE inspection_task;

-- 2. План очереди назначенных задач без целевого индекса.
EXPLAIN (ANALYZE, BUFFERS)
SELECT t.task_id, t.task_type, t.created_at, t.status,
       i.incident_id, i.node_id, n.name AS node_name
FROM inspection_task AS t
JOIN incident AS i ON i.incident_id = t.incident_id
JOIN node AS n ON n.node_id = i.node_id
WHERE t.status = 'assigned'
ORDER BY t.created_at DESC
LIMIT 50;

-- 3. Индекс поддерживает отбор задач по статусу и сортировку по времени.
CREATE INDEX idx_task_status_created
    ON inspection_task (status, created_at DESC);
ANALYZE inspection_task;

-- 4. Обычный план после создания индекса.
EXPLAIN (ANALYZE, BUFFERS)
SELECT t.task_id, t.task_type, t.created_at, t.status,
       i.incident_id, i.node_id, n.name AS node_name
FROM inspection_task AS t
JOIN incident AS i ON i.incident_id = t.incident_id
JOIN node AS n ON n.node_id = i.node_id
WHERE t.status = 'assigned'
ORDER BY t.created_at DESC
LIMIT 50;

-- Диагностически показываем индексный план даже на небольшом seed-наборе.
SET enable_seqscan = OFF;
EXPLAIN (ANALYZE, BUFFERS)
SELECT t.task_id, t.task_type, t.created_at, t.status,
       i.incident_id, i.node_id, n.name AS node_name
FROM inspection_task AS t
JOIN incident AS i ON i.incident_id = t.incident_id
JOIN node AS n ON n.node_id = i.node_id
WHERE t.status = 'assigned'
ORDER BY t.created_at DESC
LIMIT 50;
RESET enable_seqscan;
