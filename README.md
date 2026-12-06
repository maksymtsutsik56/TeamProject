# Сервісний центр МВС: переоформлення транспортного засобу

Тема 04 · Databases, KSE, осінь 2026

**Команда:** Ultimate Megatron
**Група:** 2

## Вимоги

- PostgreSQL 16 (перевірено на 16.4)
- `psql`

## Запуск

Кожен сценарій запускається в **новій чистій БД**:

```bash
dropdb --if-exists vehicle_transfer
createdb vehicle_transfer
```

`ON_ERROR_STOP=1` зупиняє скрипт на першій помилці, а не продовжує мовчки.

### 1. Процес і помилки

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql -f sql/02_data_or_generator.sql -f sql/03_process_success.sql -f sql/04_error_cases.sql
psql -d vehicle_transfer -f sql/05_rule_checks.sql
```

`05` запускається **без** `ON_ERROR_STOP`: файл навмисно порушує правила, тому помилки `ERROR` там очікувані. Очікуваний результат описаний у коментарях.

### 2. Запити та індекси

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql -f sql/02_data_or_generator.sql -f sql/02b_generate_data.sql -f sql/06_queries.sql -f sql/09_index_experiment.sql
```

Генератор `02b` запускається один раз.

### 3. Транзакція

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql -f sql/02_data_or_generator.sql -f sql/07_transaction.sql
```

Окрема БД обов'язкова: після `03` власник VW уже Олена, тому `07` у тій самій БД впаде.

### 4. Конкурентність (вручну)

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql -f sql/02_data_or_generator.sql -f sql/03_process_success.sql
```

Далі відкрийте **дві** сесії (`psql -d vehicle_transfer` у двох вікнах або дві вкладки Query Tool у pgAdmin). Виконуйте блоки з `sql/08_concurrency.sql` по черзі, як підписано в коментарях: «Сесія 1», «Сесія 2». Очікувано друга сесія чекає на блокуванні, а потім отримує помилку `23505`.

## Файли

| Файл | Що робить |
|---|---|
| `sql/01_schema.sql` | таблиці, ключі, зв'язки, обмеження |
| `sql/02_data_or_generator.sql` | початковий стан: 3 особи, 2 авто, їхні власники, паспорти, техпаспорти |
| `sql/02b_generate_data.sql` | генератор: 48 осіб з документами, авто, заяви, картки й історія власників для запитів і EXPLAIN |
| `sql/03_process_success.sql` | успішне переоформлення |
| `sql/04_error_cases.sql` | відхилені та відкликані заяви |
| `sql/05_rule_checks.sql` | навмисні порушення правил з очікуваним результатом |
| `sql/06_queries.sql` | бізнес-запити |
| `sql/07_transaction.sql` | транзакція завершення: COMMIT і ROLLBACK |
| `sql/08_concurrency.sql` | дві заяви на одне авто одночасно |
| `sql/09_index_experiment.sql` | EXPLAIN до і після індексу |

## Документація

- `docs/decisions.md`: рішення щодо моделі
- `docs/diagrams/`: ER-діаграма
- `docs/sources_and_assumptions.md`: джерела та припущення
- `docs/contributions.md`: внесок кожного
- `docs/ai_disclosure.md`: використання AI
