# Сервісний центр МВС: переоформлення транспортного засобу

Тема 04 · Databases, KSE, осінь 2026

**Команда:** Ultimate Megatron
**Група:** 2

## Вимоги

- PostgreSQL 16 (перевірено на 16.4)
- `psql`

## Запуск у чистій БД

```bash
createdb vehicle_transfer
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/02_data_or_generator.sql
```

`ON_ERROR_STOP=1` зупиняє скрипт на першій помилці, а не продовжує мовчки.

Перезапуск з нуля:

```bash
dropdb vehicle_transfer
createdb vehicle_transfer
```

## Порядок файлів

| Файл | Що робить |
|---|---|
| `sql/01_schema.sql` | таблиці, ключі, зв'язки, обмеження |
| `sql/02_data_or_generator.sql` | початковий стан: 3 особи, 2 авто, їхні власники, паспорти, техпаспорти |
| `sql/03_process_success.sql` | успішне переоформлення |
| `sql/04_error_cases.sql` | відхилені та відкликані заяви |
| `sql/05_rule_checks.sql` | навмисні порушення правил з очікуваним результатом |
| `sql/06_queries.sql` | бізнес-запити |
| `sql/07_transaction.sql` | транзакція завершення: COMMIT і ROLLBACK |
| `sql/08_concurrency.sql` | дві заяви на одне авто одночасно |
| `sql/09_index_experiment.sql` | EXPLAIN до і після індексу |

Файли запускаються по порядку, кожен після попереднього.

Для ролі 4 після кроків 01 і 02 виконайте одну команду в чистій БД. Генератор запускайте один раз.

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/02b_generate_data.sql -f sql/06_queries.sql -f sql/09_index_experiment.sql
```

## Документація

- `docs/decisions.md`: рішення щодо моделі
- `docs/diagrams/`: ER-діаграма
- `docs/sources_and_assumptions.md`: джерела та припущення
- `docs/contributions.md`: внесок кожного
- `docs/ai_disclosure.md`: використання AI
