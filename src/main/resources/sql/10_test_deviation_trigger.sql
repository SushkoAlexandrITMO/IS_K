-- Демонстрация триггера trg_detect_repeated_deviation.
-- Use-case: «Передача телеметрии» -> «Контроль параметров и выявление отклонений».
-- Узел 1, параметр 1 (напряжение): верхняя граница 11.0 кВ,
-- допуск 0.1 кВ. Значения выше 11.1 кВ считаются отклонением.
-- Порог уставки — 3 измерения за 10 минут; подаются 5 значений.
-- Запускать после 02_schema.sql и 05_seed.sql.

BEGIN;

-- Фиксируем начало тестового набора, чтобы ниже выбрать именно эти пять строк.
CREATE TEMP TABLE deviation_test_context (
    started_at TIMESTAMPTZ NOT NULL
) ON COMMIT DROP;

INSERT INTO deviation_test_context VALUES (clock_timestamp());

-- 1. Передаём пять значений напряжения за допустимой верхней границей.
-- Измерения расположены с интервалом в секунду и попадают в окно уставки.
INSERT INTO measurement (node_id, parameter_id, measured_at, value, source)
SELECT 1, 1, c.started_at + v.n * INTERVAL '1 second', v.value, 'telemetry'
FROM deviation_test_context AS c
CROSS JOIN (VALUES
    (1, 11.5::NUMERIC(16,5)),
    (2, 11.6::NUMERIC(16,5)),
    (3, 11.7::NUMERIC(16,5)),
    (4, 11.8::NUMERIC(16,5)),
    (5, 11.9::NUMERIC(16,5))
) AS v(n, value);

-- 2. Проверяем, что были добавлены все пять измерений и что триггер
-- связал их с инцидентом (после достижения порога повторов).
SELECT m.measurement_id,
       m.node_id,
       p.name AS parameter_name,
       m.measured_at,
       m.value,
       i.incident_id,
       i.incident_type,
       i.status AS incident_status,
       i.description AS incident_description
FROM deviation_test_context AS c
JOIN measurement AS m
  ON m.node_id = 1
 AND m.parameter_id = 1
 AND m.measured_at > c.started_at
 AND m.measured_at <= c.started_at + INTERVAL '5 seconds'
JOIN parameter AS p ON p.parameter_id = m.parameter_id
LEFT JOIN incident_measurement AS im ON im.measurement_id = m.measurement_id
LEFT JOIN incident AS i ON i.incident_id = im.incident_id
ORDER BY m.measured_at;

-- Демонстрация не оставляет тестовые измерения и инциденты в БД.
ROLLBACK;
