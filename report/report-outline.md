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
![img_6.png](img_6.png)DO $$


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

