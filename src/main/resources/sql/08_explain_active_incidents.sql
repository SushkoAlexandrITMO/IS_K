-- Use-case: «Контроль параметров и выявление отклонений» /
-- «Просмотр состояния узлов»: оператор видит незакрытые инциденты узла.
-- Запускать после 02_schema.sql и 05_seed.sql.

-- 1. Удаляем частичный индекс активных инцидентов.
DROP INDEX IF EXISTS idx_incident_open_by_node;
ANALYZE incident;

-- 2. План поиска активных инцидентов без целевого индекса.
EXPLAIN (ANALYZE, BUFFERS)
SELECT incident_id, incident_type, detected_at, status, description
FROM incident
WHERE node_id = 1
  AND status IN ('open','investigating','in_repair','awaiting_check')
ORDER BY detected_at DESC;

-- 3. Частичный индекс хранит только незавершённые инциденты и упорядочен
-- для выбора последних инцидентов конкретного узла.
CREATE INDEX idx_incident_open_by_node
    ON incident (node_id, detected_at DESC)
    WHERE status IN ('open','investigating','in_repair','awaiting_check');
ANALYZE incident;

-- 4. Обычный план после создания индекса.
EXPLAIN (ANALYZE, BUFFERS)
SELECT incident_id, incident_type, detected_at, status, description
FROM incident
WHERE node_id = 1
  AND status IN ('open','investigating','in_repair','awaiting_check')
ORDER BY detected_at DESC;

-- Диагностически показываем индексный план даже на небольшом seed-наборе.
SET enable_seqscan = OFF;
EXPLAIN (ANALYZE, BUFFERS)
SELECT incident_id, incident_type, detected_at, status, description
FROM incident
WHERE node_id = 1
  AND status IN ('open','investigating','in_repair','awaiting_check')
ORDER BY detected_at DESC;
RESET enable_seqscan;
