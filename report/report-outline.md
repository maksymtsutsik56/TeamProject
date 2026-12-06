# Сервісний центр МВС: переоформлення транспортного засобу

Тема 04 · Databases, KSE, осінь 2026

**Команда:** Ultimate Megatron
**Група:** 2

## Команда і сценарій

### Scope

Одна дія: перереєстрація вже зареєстрованого авто з одного власника-фізособи на іншого. Поза межами: перша реєстрація, імпорт, митниця, оплата послуг і податків, кредити й застава, спадкування.

## Джерела та припущення

### Джерела

1. Головний сервісний центр МВС. «Порядок перереєстрації транспортного засобу (інфографіка, відео)».
   https://hsc.gov.ua/index/poslugi/faq/poryadok-perereyestratsiyi-transportnogo-zasobu-infografika-video
   Дата звернення: 06.12.2026.
   На що спирається модель:
   - При зміні власника продавець і покупець подають документи, що посвідчують особу, свідоцтво про реєстрацію ТЗ і документ, що підтверджує правомірність набуття (договір купівлі-продажу). → таблиці `id_document`, `reg_certificate`, `sale_contract` і картка `document_submission_card`, яка збирає їх до заяви.
   - Подається облікова картка платника податків (РНОКПП). → РНОКПП як природний ключ `person`.

2. Головний сервісний центр МВС. «Як здійснити перереєстрацію авто з одного власника на іншого».
   https://hsc.gov.ua/yak-zdijsniti-perereyestratsiyu-avto-z-odnogo-vlasnika-na-inshogo/
   Дата звернення: 06.12.2026.
   - Огляд ТЗ не обов'язковий і проводиться на бажання сторін. → огляду в моделі немає.

### Припущення

| # | Припущення | Як це в схемі | Позначка |
|---|---|---|---|
| 1 | **Співвласність не моделюється.** В авто рівно один поточний власник. Закон допускає спільну власність; це спрощення сценарію, а не юридичне правило. | `uq_vehicle_single_current_owner`: унікальний `ownership (vehicle_id) WHERE valid_to IS NULL` | наше спрощення |
| 2 | **Фіксується лише підсумок перевірки.** Картка зберігає `accepted` / `rejected`, а не результат кожної з К1–К5 і не причину відмови. Свідомий вибір: для процесу важливо лише, чи можна завершити переоформлення. Якщо знадобиться деталізація, її дасть окрема таблиця «картка, правило, результат». | `document_submission_card.status` | наше спрощення |
| 3 | **Передача набирає чинності в момент COMMIT транзакції Т2** (`07_transaction.sql`). Старий власник отримує `valid_to = now()`, новий `valid_from = now()`. У межах транзакції `now()` однаковий, тож між власниками немає ні розриву, ні перекриття. До COMMIT інші сесії бачать старого власника. | `ownership.valid_from` / `valid_to` | наше спрощення |
| 4 | **Історія не видаляється.** Рядки `ownership` лише закриваються через `valid_to`. Відхилені й відкликані заяви лишаються з відповідним статусом, а кожна зміна статусу є в `application_status_log`. FK без `ON DELETE CASCADE` не дають видалити рядки, на які є посилання. | `ownership`, `application_status_log`, FK | наше спрощення |
| 5 | У кожного учасника є РНОКПП. | `person.rnokpp` як PK | джерело + наше спрощення |
| 6 | Документи подають самі сторони, без представника за довіреністю. | у картці лише паспорти продавця й покупця | наше спрощення |
| 7 | Огляд авто не моделюється. | немає таблиці огляду | джерело |

## Модель

### ER-діаграма

Відповідає `sql/01_schema.sql`.

```mermaid
erDiagram
    person {
        varchar rnokpp PK "РНОКПП, природний ключ"
        varchar full_name
    }

    vehicle {
        integer vehicle_id PK
        char vin UK "17 символів"
        varchar brand
        varchar model
        smallint year
    }

    ownership {
        integer ownership_id PK
        integer vehicle_id FK
        varchar owner_rnokpp FK
        integer application_id FK, UK "NULL = власник до нашої системи"
        timestamptz valid_from
        timestamptz valid_to "NULL = поточний власник, один на авто (uq_vehicle_single_current_owner)"
    }

    transfer_application {
        integer application_id PK
        integer vehicle_id FK
        varchar seller_rnokpp FK "person"
        varchar buyer_rnokpp FK "person"
        varchar status "submitted / completed / rejected / withdrawn; одна submitted на авто (uq_vehicle_open_application)"
    }

    application_status_log {
        integer log_id PK
        integer application_id FK
        varchar old_status "NULL для першого запису"
        varchar new_status
        timestamptz changed_at
    }

    id_document {
        integer id_document_id PK
        varchar holder_rnokpp FK
        varchar doc_number UK
        date valid_until
        boolean is_revoked
    }

    reg_certificate {
        integer reg_certificate_id PK
        integer vehicle_id FK
        varchar cert_number UK
        date issued_at
        boolean is_revoked
    }

    sale_contract {
        integer sale_contract_id PK
        integer vehicle_id FK "яке авто в договорі"
        varchar seller_rnokpp FK "person"
        varchar buyer_rnokpp FK "person"
        varchar contract_number UK
        date signed_at
    }

    document_submission_card {
        integer card_id PK
        integer application_id FK
        integer seller_id_doc_id FK "id_document, NULL = не подано"
        integer buyer_id_doc_id FK "id_document, NULL = не подано"
        integer reg_certificate_id FK "NULL = не подано"
        integer sale_contract_id FK "NULL = не подано"
        varchar status "pending / accepted / rejected"
    }

    person ||--o{ ownership : "володіє"
    vehicle ||--o{ ownership : "історія власників"
    vehicle ||--o{ transfer_application : "предмет заяви"
    person ||--o{ transfer_application : "продавець"
    person ||--o{ transfer_application : "покупець"
    transfer_application |o--o| ownership : "створює власника"
    transfer_application ||--|{ application_status_log : "журнал статусів"
    transfer_application ||--o{ document_submission_card : "картки подання"

    person ||--o{ id_document : "має паспорт"
    vehicle ||--o{ reg_certificate : "має техпаспорт"
    vehicle ||--o{ sale_contract : "предмет договору"
    person ||--o{ sale_contract : "продавець у договорі"
    person ||--o{ sale_contract : "покупець у договорі"

    id_document |o--o{ document_submission_card : "паспорт продавця"
    id_document |o--o{ document_submission_card : "паспорт покупця"
    reg_certificate |o--o{ document_submission_card : "техпаспорт"
    sale_contract |o--o{ document_submission_card : "договір"
```

### Таблиці: 9

**Реєстр**
- `person`: будь-яка особа. PK = РНОКПП.
- `vehicle`: незмінні дані авто (VIN, марка, модель, рік). Колонки «власник» немає.
- `ownership`: історія власників. Поточний власник = рядок з `valid_to IS NULL`. Рядки не видаляються, лише закриваються.

**Процес**
- `transfer_application`: заява (авто, продавець, покупець, статус).
- `application_status_log`: кожна зміна статусу заяви з часом.

**Документи**
- `id_document`: паспорт / ID-картка, належить особі.
- `reg_certificate`: техпаспорт, належить авто.
- `sale_contract`: договір купівлі-продажу (авто + продавець + покупець).
- `document_submission_card`: пакет документів до заяви: 4 посилання на документи + статус перевірки. До однієї заяви може бути кілька карток (перша відхилена, друга прийнята).

### Ключі

- `person.rnokpp` — природний ключ (`VARCHAR(10)`, рівно 10 цифр). Усі FK на особу мають `ON UPDATE CASCADE`.
- Решта таблиць — сурогатні `INTEGER GENERATED ALWAYS AS IDENTITY`. Вставляти власні ID не можна; у даних зв'язки шукаються за VIN і номерами документів.
- Природні ключі документів і авто захищені `UNIQUE`: `vin`, `doc_number`, `cert_number`, `contract_number`.

### Що тримає схема

| # | Правило | Механізм |
|---|---|---|
| С1 | У кожного рядка унікальний ключ | `PRIMARY KEY` |
| С2 | Посилання ведуть на існуючі рядки, історію не видалити | FK (`ON DELETE NO ACTION` за замовчуванням) |
| С3 | Виправлений РНОКПП оновлюється скрізь | `ON UPDATE CASCADE` |
| С4 | РНОКПП = 10 цифр | `chk_person_rnokpp_format` |
| С5 | VIN = 17 символів без I, O, Q; рік 1900–2027 | `chk_vehicle_vin_format`, `chk_vehicle_year` |
| С6 | VIN і номери документів унікальні | `UNIQUE` |
| С7 | Лише відомі статуси | `chk_application_status`, `chk_card_status`, `chk_log_old_status`, `chk_log_new_status` |
| С8 | Період володіння коректний | `chk_ownership_period` |
| С9 | Запис у лозі змінює статус | `chk_log_status_changed` |
| С10 | Одна заява створює не більше одного власника | `UNIQUE (ownership.application_id)` |
| С11 | В авто лише один поточний власник | `uq_vehicle_single_current_owner` (унікальний індекс `WHERE valid_to IS NULL`) |
| С12 | На авто лише одна відкрита заява | `uq_vehicle_open_application` (унікальний індекс `WHERE status = 'submitted'`) |
| С13 | Продавець ≠ покупець | `chk_seller_buyer_different` |

Статуси заяви: `submitted`, `completed`, `rejected`, `withdrawn`. Статуси картки: `pending`, `accepted`, `rejected`.

### Що схема НЕ тримає (свідомо)

- **Причина відмови картки** не зберігається, є лише статус `rejected`.
- Решта бізнес-правил (продавець = поточний власник, документи від сторін заяви, не прострочені, завершення лише з `accepted` карткою) — Роль 2 і 3.

### Нормалізація

#### Свідомий відступ від номалізації 
поточний статус є і в **transfer_application.status**, і в останньому рядку **application_status_log**. Можна звичайно зберігати статус лише в лозі й щоразу шукати останній запис. Але це краще, бо поточний статус читається без пошуку по лозі. Узгодженість гарантує транзакція, яка оновлює їх обдивох разом.

#### Марка й модель - колонки **vehicle**, без довідника
**brand** і **model** зберігаються в **vehicle**. Можна було альтернативно зробити довідники марок і моделей, але це не так важливо саме для логіки документів,заяв і їх перевірок так само як і можлива залежність моделі від марки. 

#### **full_name** - ПІБ у одному полі
 Я вирішив тримати ПІБ повністю в одній колонці, не бачу сенсу тримати це у окремих, ідентифікує людину саме податковий, ім'я майже нема у базі і щось з ПІБ окремо немає сенсу.

## Model and bussines rules

### Правила:

**Правило: Л1**
Таблиця: ownerhip
Механізм: частковий індекс
Чому цей механізм: він підходить для порівняння кількох рядків однієї таблиці
Що зламається без цього правила: Авто могло б мати двох поточних власників одночасно
Результат перевірки: Додаткового поточного власника записати не можна

**Правило: Л2**
Таблиця: transfer_application
Механізм: частковий індекс
Чому цей механізм: він підходить для порівняння кількох рядків однієї таблиці
Що зламається без цього правила: можна буде робити більше одної заявки на передачу авто
Результат перевірки: Додаткового поточну заявку не можна зробити

**Правило: Л3**
Таблиця: transfer_application
Механізм: check
Чому цей механізм: його достатньо, щоб порівняти значення в рядку
Що зламається без цього правила: власник може бути і покупцем
Результат перевірки: встановити щоб власник і покупець був одною людиною не можна

# 

### К1-К5:

**К1**
Що перевіряє: Перевіряє чи подано всі технічні документи, два паспорта, техпаспорт, договір
Що зламається без неї: можна подати не повний пакет документів, що є порішенням бізнес правил


**К2**
Що перевіряє: Паспорт продавця в картці надежить продавцю із заяви, а паспорт покупця, покупцю із заяви
Що зламається без неї: можна буде дати різні пасоприти в картці та в заяві

**К3**
Що перевіряє: що техпаспорт від того самого авто, що в заяві і не анульований
Що зламається без неї: можна буде дати інший або анульований паспорт

**К4**
Що перевіряє: у договорі те саме авто, покупець, продавець, що і в заяві на покупук(sale contract)
Що зламається без неї: без цього можуть бути ліві люди в договорі та в картці

**К5**
Що перевіряє: Обидва паспорти покупці та продавця не просроченні і е анульовані
Що зламається без неї: можна юуде вставити анульований або просроченний паспорт


картка отримує accepted коли виконується всі умови від к1 до к5, інакше rejected, і ще коли якийсь документ не дали, то к1 це ловить і rejected


## Setup and procces demonstration

### Запуск

Кожен сценарій запускається в **новій чистій БД**:

```bash
dropdb --if-exists vehicle_transfer
createdb vehicle_transfer
```

`ON_ERROR_STOP=1` зупиняє скрипт на першій помилці, а не продовжує мовчки.

#### 1. Процес і помилки

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql -f sql/02_data_or_generator.sql -f sql/03_process_success.sql -f sql/04_error_cases.sql
psql -d vehicle_transfer -f sql/05_rule_checks.sql
```

`05` запускається **без** `ON_ERROR_STOP`: файл навмисно порушує правила, тому помилки `ERROR` там очікувані. Очікуваний результат описаний у коментарях.

#### 2. Запити та індекси

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql -f sql/02_data_or_generator.sql -f sql/02b_generate_data.sql -f sql/06_queries.sql -f sql/09_index_experiment.sql
```

Генератор `02b` запускається один раз.

#### 3. Транзакція

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql -f sql/02_data_or_generator.sql -f sql/07_transaction.sql
```

Окрема БД обов'язкова: після `03` власник VW уже Олена, тому `07` у тій самій БД впаде.

#### 4. Конкурентність (вручну)

```bash
psql -v ON_ERROR_STOP=1 -d vehicle_transfer -f sql/01_schema.sql -f sql/02_data_or_generator.sql -f sql/03_process_success.sql
```

Далі відкрийте **дві** сесії (`psql -d vehicle_transfer` у двох вікнах або дві вкладки Query Tool у pgAdmin). Виконуйте блоки з `sql/08_concurrency.sql` по черзі, як підписано в коментарях: «Сесія 1», «Сесія 2». Очікувано друга сесія чекає на блокуванні, а потім отримує помилку `23505`.

### Кейси

A
Стан до: власник BMW -  продавець і статус картки pending
Дія: запувнкли картку без договору
Очікування: картка стане rejected(за K1) і власник лишиться той самий
Фактично: так і сталося
Висновок: цей кейсь важливий, щоб показати що наші K правила працють та не пропускають не валідну заявку

В
Стан до: власником BMW є Петро, заява має статус submitted, а картка документів — accepted.
Дія: змінюємо дату закінчення терміну дії паспорта продавця, імітуючи ситуацію, коли паспорт став недійсним після прийняття картки документів. Запускаємо транзакцію Т2.
Очікування: повторна перевірка правила К5 не дозволить завершити переоформлення автомобіля. Власник, статус заяви та журнал залишаться незмінними.
Фактично: після виконання Т2 власником BMW залишився Петро, статус заяви залишився submitted, новий запис у журналі не з'явився.
Висновок: повторна перевірка правила К5 у транзакції Т2 запобігає переоформленню автомобіля з простроченим паспортом, навіть якщо картка документів має статус accepted
![img_22.png](img_22.png)
![img_24.png](img_24.png)
![img_25.png](img_25.png)
![img_26.png](img_26.png)
![img_27.png](img_27.png)

С
Стан до: автомобіль Volkswagen має одного поточного власника та не має відкритих заяв зі статусом submitted.
Дія: у двох окремих сесіях одночасно запускаємо транзакції створення заяви на переоформлення одного автомобіля для різних покупців.
Очікування: перша транзакція блокує автомобіль за допомогою FOR UPDATE, а друга очікує завершення першої. Після збереження першої заяви друга не може бути створена через обмеження Л2.
Фактично: друга транзакція очікувала завершення першої. Після виконання COMMIT першої транзакції друга отримала доступ до автомобіля, але спроба створити ще одну відкриту заяву призвела до помилки порушення унікального індексу.
Висновок: блокування FOR UPDATE забезпечує послідовне виконання конкурентних операцій над одним автомобілем, а частковий унікальний індекс забезпечує дотримання правила Л2.
![img_28.png](img_28.png)
![img_29.png](img_29.png)
![img_30.png](img_30.png)


D
Стан до: власник BMW -  продавець і статус картки submitted
Дія: змінили статус заяви однією транзакцією на withdraw і дописали рядок в журналі(logs)
Очікування: з'явився перехід на новий статус, власник залиився
Фактично: спрацювало як і очікувалося
Висновок: відкрикана заявк не змінилоа власника авто, а статус змінився разом із журналом, однією транзакцією і історія заявки залишається повною

Е

Ідемпотентність - це властивість операції, за якої її повторне виконання 
не призводить до додаткових змін у системі.

Перед цим виконаємо, наприклад, транзакцію Т2 (розділ транзакцій, нижче).
Отже, запустимо Т2 знову і знову перевіримо власників автомобіля, статус заявки та журнал

Запустили Т2
![img_10.png](img_10.png)

І перевіряємо власників автомобіля, статус заявки та журнал
![img_11.png](img_11.png)
![img_12.png](img_12.png)
![img_13.png](img_13.png)

Після повторного запуску нічого не змінилось, отже, тест на ідемпотентність успішно пройдений







## Transactions, ROLLBACK

**T1** 

Т1 створює заяву на переоформлення автомобіля та записує її створення в журнал.

У транзакції виконується:
- Блокування автомобіля за допомогою FOR UPDATE для захисту від конкурентного створення заяв
- Перевірка чи є продавець поточним власником автомобіля
- Створення заяви зі статусом submitted
- Додавання запису в application_status_log
- Збереження змін за допомогою COMMIT

Для початку перевіримо хто зараз є власником автомобіля, що використовується в Т1:
![img.png](img.png)

Запускаємо Т1 - транзакція успішна
![img_1.png](img_1.png)

Можна побачити що заявка та запис в журналі успішно створені
![img_2.png](img_2.png)
![img_3.png](img_3.png)

Отже, Т1 успішно створює заяву та відповідний запис у журналі.

###

**Т2**

Т2 завершує переоформлення автомобіля, змінює його власника та записує зміну статусу заяви в журнал.

У транзакції виконується:
- Блокування автомобіля та відкритої заяви за допомогою FOR UPDATE
- Перевірка чи є продавець поточним власником автомобіля
- Перевірка статусу картки документів та дійсності паспортів (К5)
- Закриття запису попереднього власника
- Створення запису про нового власника
- Зміна статусу заяви на completed
- Додавання запису в application_status_log
- Збереження змін за допомогою COMMIT

Перед тестуванням Т2 треба виконати підготовчу роботу — створити договір купівлі-продажу в таблиці sale_contract 
та картку документів у таблиці document_submission_card зі статусом accepted.
Для тестування Т2 статус картки встановлюємо вручну

Створимо договір
![img_4.png](img_4.png)

Створимо картку
![img_5.png](img_5.png)

Тестуємо Т2 - успіх
![img_6.png](img_6.png)


Далі перевіряємо власників автомобіля, статус заявки та журнал
![img_7.png](img_7.png)
![img_8.png](img_8.png)
![img_9.png](img_9.png)

Отже, Т2 успішно змінює власника автомобіля, статус заяви та додає запис у журнал

###


**ROLLBACK**

Для демонстрації варто змінити Т1 - зробити заявку для BMW.
Замінимо VIN, продавця та покупателя, та запустимо транзакцію:
![img_14.png](img_14.png)
![img_15.png](img_15.png)

Створимо договір куплі-продажу BMW
![img_16.png](img_16.png)

Створимо картку документів
![img_17.png](img_17.png)
![img_18.png](img_18.png)

До виконання Т2 власником BMW є Петро. Для демонстрації ROLLBACK змінимо VIN автомобіля в Т2 на VIN BMW та замінимо COMMIT на ROLLBACK.
Очікуємо, що всі зміни, виконані в межах транзакції, будуть скасовані.
![img_19.png](img_19.png)

Тепер перевіримо, чи відмінились ці зміни
![img_20.png](img_20.png)
![img_23.png](img_23.png)
![img_21.png](img_21.png)

Після виконання ROLLBACK власник автомобіля та статус заяви не змінилися, новий запис у журналі не з'явився. Зміни транзакції не були збережені.

## Запити та перевірка індексу

Реєстратор отримав VIN `TST00000000000001` і перевіряє власника та історію передач. 1 березня Анна продала авто Богдану. 4 березня Богдан відкликав заяву на продаж Вірі. Запит поточного стану повернув Богдана, а запит історії — одну передачу від Анни до Богдана. У черзі перевірки залишилась одна заява на авто з VIN, що закінчується на `04`. Підсумок за березень — 3 завершені, 1 відхилена та 1 відкликана заява.

У тестовому наборі 50 авто, 53 періоди володіння та 6 заяв на 4 авто. У PostgreSQL 16.16 порівняли повторні читання за тим самим VIN. Єдина зміна — пробний індекс `ownership (vehicle_id, valid_from)` для пошуку періодів володіння одного авто за датою.

| Запит | Рядки (оцінка / факт) | Звернення до буферів (shared hit) | Час виконання |
|---|---|---|---|
| Поточний власник | 1 / 1 | 4 | 0,057 мс |
| Історія до індексу | 1 / 1 | 7 | 0,129 мс |
| Історія після індексу | 1 / 1 | 7 | 0,073 мс |

Для поточного власника PostgreSQL прочитав 53 рядки `ownership` послідовно й залишив 50 чинних. Для історії обидва плани використали наявний `ownership_application_id_key` для зв’язку із заявами. В обох випадках отримали ту саму передачу. Різниця часу одного запуску мала, план і кількість звернень до буферів однакові. Для цього навантаження залишаємо наявні індекси: додатковий зайняв 16 КіБ і потребував би оновлення при кожній новій передачі.

Повні плани друкує [скрипт експерименту](../sql/09_index_experiment.sql).

### Вивід PostgreSQL

<details>
<summary>Поточний власник</summary>

```text
QUERY PLAN
Nested Loop  (cost=1.78..3.72 rows=1 width=37) (actual time=0.029..0.031 rows=1 loops=1)
  Buffers: shared hit=4
  ->  Hash Join  (cost=1.64..3.31 rows=1 width=29) (actual time=0.023..0.025 rows=1 loops=1)
        Hash Cond: (o.vehicle_id = v.vehicle_id)
        Buffers: shared hit=2
        ->  Seq Scan on ownership o  (cost=0.00..1.53 rows=50 width=15) (actual time=0.004..0.007 rows=50 loops=1)
              Filter: (valid_to IS NULL)
              Rows Removed by Filter: 3
              Buffers: shared hit=1
        ->  Hash  (cost=1.62..1.62 rows=1 width=22) (actual time=0.007..0.007 rows=1 loops=1)
              Buckets: 1024  Batches: 1  Memory Usage: 9kB
              Buffers: shared hit=1
              ->  Seq Scan on vehicle v  (cost=0.00..1.62 rows=1 width=22) (actual time=0.002..0.004 rows=1 loops=1)
                    Filter: (vin = 'TST00000000000001'::bpchar)
                    Rows Removed by Filter: 49
                    Buffers: shared hit=1
  ->  Index Scan using person_pkey on person p  (cost=0.14..0.40 rows=1 width=30) (actual time=0.004..0.004 rows=1 loops=1)
        Index Cond: ((rnokpp)::text = (o.owner_rnokpp)::text)
        Buffers: shared hit=2
Planning:
  Buffers: shared hit=188
Planning Time: 0.516 ms
Execution Time: 0.057 ms
```

</details>

<details>
<summary>Історія до індексу</summary>

```text
QUERY PLAN
Sort  (cost=5.85..5.85 rows=1 width=50) (actual time=0.063..0.064 rows=1 loops=1)
  Sort Key: o.valid_from, a.application_id
  Sort Method: quicksort  Memory: 25kB
  Buffers: shared hit=7
  ->  Nested Loop  (cost=3.87..5.84 rows=1 width=50) (actual time=0.052..0.057 rows=1 loops=1)
        Buffers: shared hit=7
        ->  Hash Join  (cost=3.73..5.45 rows=1 width=42) (actual time=0.045..0.050 rows=1 loops=1)
              Hash Cond: ((seller.rnokpp)::text = (a.seller_rnokpp)::text)
              Buffers: shared hit=5
              ->  Seq Scan on person seller  (cost=0.00..1.51 rows=51 width=30) (actual time=0.003..0.005 rows=51 loops=1)
                    Buffers: shared hit=1
              ->  Hash  (cost=3.72..3.72 rows=1 width=34) (actual time=0.034..0.035 rows=1 loops=1)
                    Buckets: 1024  Batches: 1  Memory Usage: 9kB
                    Buffers: shared hit=4
                    ->  Hash Join  (cost=2.88..3.72 rows=1 width=34) (actual time=0.029..0.032 rows=1 loops=1)
                          Hash Cond: (o.vehicle_id = v.vehicle_id)
                          Buffers: shared hit=4
                          ->  Merge Join  (cost=1.24..2.01 rows=26 width=38) (actual time=0.015..0.017 rows=3 loops=1)
                                Merge Cond: (o.application_id = a.application_id)
                                Buffers: shared hit=3
                                ->  Index Scan using ownership_application_id_key on ownership o  (cost=0.14..12.94 rows=53 width=27) (actual time=0.005..0.006 rows=4 loops=1)
                                      Buffers: shared hit=2
                                ->  Sort  (cost=1.10..1.11 rows=3 width=15) (actual time=0.008..0.008 rows=3 loops=1)
                                      Sort Key: a.application_id
                                      Sort Method: quicksort  Memory: 25kB
                                      Buffers: shared hit=1
                                      ->  Seq Scan on transfer_application a  (cost=0.00..1.07 rows=3 width=15) (actual time=0.002..0.003 rows=3 loops=1)
                                            Filter: ((status)::text = 'completed'::text)
                                            Rows Removed by Filter: 3
                                            Buffers: shared hit=1
                          ->  Hash  (cost=1.62..1.62 rows=1 width=4) (actual time=0.006..0.006 rows=1 loops=1)
                                Buckets: 1024  Batches: 1  Memory Usage: 9kB
                                Buffers: shared hit=1
                                ->  Seq Scan on vehicle v  (cost=0.00..1.62 rows=1 width=4) (actual time=0.001..0.003 rows=1 loops=1)
                                      Filter: (vin = 'TST00000000000001'::bpchar)
                                      Rows Removed by Filter: 49
                                      Buffers: shared hit=1
        ->  Index Scan using person_pkey on person buyer  (cost=0.14..0.38 rows=1 width=30) (actual time=0.005..0.005 rows=1 loops=1)
              Index Cond: ((rnokpp)::text = (o.owner_rnokpp)::text)
              Buffers: shared hit=2
Planning:
  Buffers: shared hit=16
Planning Time: 0.235 ms
Execution Time: 0.129 ms
```

</details>

<details>
<summary>Історія після індексу</summary>

```text
QUERY PLAN
Sort  (cost=5.85..5.85 rows=1 width=50) (actual time=0.037..0.038 rows=1 loops=1)
  Sort Key: o.valid_from, a.application_id
  Sort Method: quicksort  Memory: 25kB
  Buffers: shared hit=7
  ->  Nested Loop  (cost=3.87..5.84 rows=1 width=50) (actual time=0.030..0.035 rows=1 loops=1)
        Buffers: shared hit=7
        ->  Hash Join  (cost=3.73..5.45 rows=1 width=42) (actual time=0.027..0.031 rows=1 loops=1)
              Hash Cond: ((seller.rnokpp)::text = (a.seller_rnokpp)::text)
              Buffers: shared hit=5
              ->  Seq Scan on person seller  (cost=0.00..1.51 rows=51 width=30) (actual time=0.001..0.003 rows=51 loops=1)
                    Buffers: shared hit=1
              ->  Hash  (cost=3.72..3.72 rows=1 width=34) (actual time=0.021..0.021 rows=1 loops=1)
                    Buckets: 1024  Batches: 1  Memory Usage: 9kB
                    Buffers: shared hit=4
                    ->  Hash Join  (cost=2.88..3.72 rows=1 width=34) (actual time=0.017..0.019 rows=1 loops=1)
                          Hash Cond: (o.vehicle_id = v.vehicle_id)
                          Buffers: shared hit=4
                          ->  Merge Join  (cost=1.24..2.01 rows=26 width=38) (actual time=0.009..0.010 rows=3 loops=1)
                                Merge Cond: (o.application_id = a.application_id)
                                Buffers: shared hit=3
                                ->  Index Scan using ownership_application_id_key on ownership o  (cost=0.14..12.94 rows=53 width=27) (actual time=0.003..0.003 rows=4 loops=1)
                                      Buffers: shared hit=2
                                ->  Sort  (cost=1.10..1.11 rows=3 width=15) (actual time=0.005..0.005 rows=3 loops=1)
                                      Sort Key: a.application_id
                                      Sort Method: quicksort  Memory: 25kB
                                      Buffers: shared hit=1
                                      ->  Seq Scan on transfer_application a  (cost=0.00..1.07 rows=3 width=15) (actual time=0.001..0.002 rows=3 loops=1)
                                            Filter: ((status)::text = 'completed'::text)
                                            Rows Removed by Filter: 3
                                            Buffers: shared hit=1
                          ->  Hash  (cost=1.62..1.62 rows=1 width=4) (actual time=0.004..0.005 rows=1 loops=1)
                                Buckets: 1024  Batches: 1  Memory Usage: 9kB
                                Buffers: shared hit=1
                                ->  Seq Scan on vehicle v  (cost=0.00..1.62 rows=1 width=4) (actual time=0.001..0.003 rows=1 loops=1)
                                      Filter: (vin = 'TST00000000000001'::bpchar)
                                      Rows Removed by Filter: 49
                                      Buffers: shared hit=1
        ->  Index Scan using person_pkey on person buyer  (cost=0.14..0.38 rows=1 width=30) (actual time=0.003..0.003 rows=1 loops=1)
              Index Cond: ((rnokpp)::text = (o.owner_rnokpp)::text)
              Buffers: shared hit=2
Planning:
  Buffers: shared hit=20
Planning Time: 0.224 ms
Execution Time: 0.073 ms
```

</details>

Розмір індексу в байтах і перевірка збігу рядків:

```text
index_bytes
16384
same_results
t
```


## Contribution record

Учасник: Сафандула Олександр

Роль 2: Бізнес правила, перевірка картки документів, кейси помилок

Артефакти: секція правил у 01_schema.sql, 05_rule_checks.sql, 04_erorr_cases.sql(кейси A, D) і розділ бізнес правила у звіті

Рішення і перевірка:
Обрав механізми для тьор правил(частові індеки та check)
Перевірив навмисно поршивиши правила і запуском кейсів, стан до і після і порівняння із очікуванним резльтатом


Учасник: Остапова Олена

Роль 3: Транзакції та конкурентність

Артефакти: 03_process_success.sql, 07_transaction.sql, 08_concurrency.sql та розділ звіту про транзакції, кейси B, C, E, таблиця Т1|Т2 та ідемпотентність.

Рішення і перевірка:
Створила дві транзакції: Т1 для створення заяви та Т2 для завершення переоформлення автомобіля.
Використала SELECT FOR UPDATE для блокування автомобіля, щоб друга транзакція чекала завершення першої.
Завдяки частковому унікальному індексу друга сесія при спробі створити ще одну відкриту заяву отримує помилку 23505.
Перевірила роботу транзакцій в pgAdmin, порівняла стан БД до та після COMMIT і ROLLBACK. 
Перевірила конкурентність за допомогою двох сесій та ідемпотентність повторним запуском Т2.




#

Учасник: Максим [прізвище]

Роль 1: модель і схема; злиття в main і здача

Артефакти: 01_schema.sql (таблиці, ключі, зв'язки, обмеження формату), 02_data_or_generator.sql, docs/diagrams/er_diagram.md, docs/decisions.md, docs/role1_handout.md, README.md, docs/sources_and_assumptions.md

Ключове рішення:
Історія власників через таблицю ownership з valid_from/valid_to замість колонки «власник» у vehicle: поточний власник = valid_to IS NULL, історія не губиться і не дублюється.
РНОКПП — природний ключ person; решта ключів сурогатні (IDENTITY), бо в заяв, карток, документів і логу немає стабільного природного ідентифікатора.

Як перевірено:
Запуск схеми й даних у чистій БД (PostgreSQL 16.4). Навмисні порушення обмежень: VIN з літерою O, рік 2030, РНОКПП із 9 цифр, другий поточний власник авто. Усі відхилені, а коректні дані вставляються.


#

Учасник: Сердюк Сергій

Роль 4: Запити і performance

У гілці role4-queries закомітив генератор тестових даних, 4 SQL-запити та експеримент з індексом. Додав результати EXPLAIN до звіту

## AI disclosure

Сафандула Олександр:

мінімальні тестові данні для перевірки Л2 і підгоотовчі данні для кейсу A

Внутрішній план роботи команди та розподіл ролей

виправляв синтактис та помагав брейнштормити

Claude, 06.12.2026 — аналіз готовності проєкту й план дій; код AI не змінював.

ще клод зібрав звіт(вже із готових частин, які ми самі писали) та зробив презентацію

#


Остапова Єлєна:
- допомога з коригуванням структури для Т2.3
- струрування текстового опису транзакцій
- допомога у формуванні сценарію 03_process_success.sql на основі вже написаних транзакцій
- коригування синтаксису для тестових запитів у pg admin
- допомога у формуванні сценарію 03_process_success.sql на основі вже написаних транзакцій



#
Сердюк Сергій:
Валідація синтаксису коду, перевірки.
Генератор рандомних 48 записів.


#
Максим:
- Claude (Anthropic): пояснення понять (природні й сурогатні ключі, нормалізація, індекси), обговорення варіантів моделі.
- Вибір сутностей і ключів, відмова від таблиць співробітника, сервісного центру й огляду, модель картки документів — власні рішення; Claude допомагав оформити їх у DDL і mermaid-діаграму.
- Згенеровано Claude: 02_data_or_generator.sql, README.md, docs/diagrams/er_diagram.md, docs/role1_handout.md, правки в 01_schema.sql (формат VIN, межа року, VARCHAR(10) для РНОКПП), заміна тестових VIN у 05_rule_checks.sql, чернетка docs/sources_and_assumptions.md.
