# Архитектура приложения

Общая UML-диаграмма классов: [system-class-diagram.mmd](system-class-diagram.mmd).

## Слои

- `api` — REST-контроллеры, принимают HTTP-запросы и передают их сервисам.
- `service` — бизнес-сценарии UC-01…UC-08 и UC-17, проверка входа и последовательность вызовов.
- `storage` — JDBC-адаптеры. Они вызывают функции и процедуры PostgreSQL; доменные SQL-запросы здесь не переписываются.
- `storage.dto` — структуры результатов БД, которые сервисы возвращают через HTTP.
- PostgreSQL — ограничения, транзакционные проверки, PL/pgSQL-routines и таблицы схемы.

## Соответствие use-case

| Сценарий | Основные компоненты | Действие в БД |
|---|---|---|
| Просмотр узлов/состояния и история измерений | `NodeController` → `NodeService` → `NodeStorage` | `get_nodes_for_user`, `get_node_status`, `get_measurement_history` |
| Передача телеметрии и выявление отклонений | `NodeController` → `NodeService` → `NodeStorage` | `record_telemetry`; триггер создаёт/обновляет связи инцидента |
| Ручная корректировка и восстановление | `NodeController` → `NodeService` → `NodeStorage` | `correct_node_data`, `confirm_node_restoration` |
| Инциденты, проверки, ремонт и решения | `OperationsController` → `IncidentService` → `OperationsStorage` | routines из `04_routines.sql` и `11_use_case_api.sql` |
| UC-08, согласование вывода узла | `OperationsController` → `OutageService` → `OperationsStorage` | routines из `uc08_outage_workflow.sql`, затем `register_outage` |
| UC-17, справочник узлов, линий и уставок | `NodeRegistryController` → `NodeRegistryService` → `NodeRegistryStorage` | `get_node_registry`, `save_node_configuration` |

Скрипты БД запускаются вручную в порядке из `sql/11_use_case_api_README.md`.
Подключение задаётся через `DB_URL`, `DB_USER`, `DB_PASSWORD`.
