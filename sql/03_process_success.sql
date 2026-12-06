-- Сценарій успішного переоформлення автомобіля VW Golf
-- Запускаємо на чистій БД після файлів 01 та 02
-- Боже поможи


-- 1. Перевіряємо стан до переоформлення

-- Перевіряємо, хто зараз є власником автомобіля
-- очікую: Іван
SELECT * FROM ownership
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND valid_to IS NULL;

-- Перевіряємо, чи є відкриті заяви на цей автомобіль
-- очікую: немає відкритих заяв
SELECT * FROM transfer_application
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND status = 'submitted';


-- 2. Створюємо заяву на переоформлення
-- Тут вставлена транзакція Т1 з файлу 07_transaction.sql
-- В ній ми перевіряємо власника автомобіля, створюємо заяву
-- та записуємо її створення в журнал

BEGIN;

-- Т1.1 - блокуємо автомобіль
-- очікую: vehicle_id автомобіля VW
SELECT vehicle_id FROM vehicle
WHERE vin = 'WVWZZZ1KZ6W000001'
FOR UPDATE;

-- Т1.2 - перевіряємо чи продавець є власником автомобіля та створюємо заяву
INSERT INTO transfer_application (vehicle_id, seller_rnokpp, buyer_rnokpp)
VALUES (
    (SELECT vehicle_id FROM ownership
     WHERE vehicle_id = (
         SELECT vehicle_id FROM vehicle
         WHERE vin = 'WVWZZZ1KZ6W000001'
     )
     AND valid_to IS NULL
     AND owner_rnokpp = '3012345678'),
     '3012345678',
     '3198765432'
);

-- Т1.3 - записуємо створення заяви в журнал
INSERT INTO application_status_log (application_id, old_status, new_status)
VALUES (
    (SELECT application_id FROM transfer_application
     WHERE vehicle_id = (
         SELECT vehicle_id FROM vehicle
         WHERE vin = 'WVWZZZ1KZ6W000001'
     )
     AND status = 'submitted'),
    NULL,
    'submitted'
);

COMMIT;

-- Перевіряємо, чи створилась заява після виконання Т1
-- очікую: заява зі статусом submitted
SELECT * FROM transfer_application
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
);


-- 3. Створюємо договір та картку поданих документів

-- Створюємо договір купівлі-продажу між Іваном та Оленою
INSERT INTO sale_contract (
    vehicle_id, seller_rnokpp, buyer_rnokpp,
    contract_number, signed_at
)
VALUES (
    (SELECT vehicle_id FROM vehicle
     WHERE vin = 'WVWZZZ1KZ6W000001'),
    '3012345678',
    '3198765432',
    'SC-0001',
    CURRENT_DATE
);

-- Створюємо картку документів для нашої заяви
-- Знаходимо потрібні паспорти, техпаспорт та договір за їх номерами
-- Статус картки за замовчуванням буде pending
INSERT INTO document_submission_card (
    application_id, seller_id_doc_id, buyer_id_doc_id,
    reg_certificate_id, sale_contract_id
)
VALUES (
    (SELECT application_id FROM transfer_application
     WHERE vehicle_id = (
         SELECT vehicle_id FROM vehicle
         WHERE vin = 'WVWZZZ1KZ6W000001'
     )
     AND status = 'submitted'),

    (SELECT id_document_id FROM id_document
     WHERE doc_number = 'ID-000123456'),

    (SELECT id_document_id FROM id_document
     WHERE doc_number = 'ID-000654321'),

    (SELECT reg_certificate_id FROM reg_certificate
     WHERE cert_number = 'CXX123456'),

    (SELECT sale_contract_id FROM sale_contract
     WHERE contract_number = 'SC-0001')
);

-- Перевіряємо, чи створилась картка документів
-- очікую: картка зі статусом pending
SELECT * FROM document_submission_card;


-- 4. Перевіряємо документи за правилами К1-К5
-- Тут вставлений блок перевірки правил з файлу 05_rule_checks.sql
-- Якщо всі умови виконуються, статус картки змінюється на accepted,
-- в іншому випадку на rejected

UPDATE document_submission_card
SET status = CASE
    WHEN k.all_documents_present
    AND k.seller_id_doc_valid
    AND k.buyer_id_doc_valid
    AND k.reg_certificate_valid
    AND k.sale_contract_valid
    AND k.seller_id_doc_usable
    AND k.buyer_id_doc_usable
    THEN 'accepted'
    ELSE 'rejected'
END
FROM (

    SELECT card_id,

    -- К1 - перевіряємо наявність всіх документів
    (seller_id_doc.id_document_id IS NOT NULL
    AND buyer_id_doc.id_document_id IS NOT NULL
    AND reg_certificate.reg_certificate_id IS NOT NULL
    AND sale_contract.sale_contract_id IS NOT NULL)
    AS all_documents_present,

    -- К2 - перевіряємо, чи належать паспорти продавцю та покупцю
    (transfer_application.seller_rnokpp = seller_id_doc.holder_rnokpp)
    AS seller_id_doc_valid,

    (transfer_application.buyer_rnokpp = buyer_id_doc.holder_rnokpp)
    AS buyer_id_doc_valid,

    -- К3 - перевіряємо відповідність та чинність техпаспорта
    (reg_certificate.vehicle_id = transfer_application.vehicle_id
    AND reg_certificate.is_revoked = FALSE)
    AS reg_certificate_valid,

    -- К4 - перевіряємо, чи відповідає договір нашій заяві
    (sale_contract.seller_rnokpp = transfer_application.seller_rnokpp
    AND sale_contract.buyer_rnokpp = transfer_application.buyer_rnokpp
    AND sale_contract.vehicle_id = transfer_application.vehicle_id)
    AS sale_contract_valid,

    -- К5 - перевіряємо, чи паспорти не прострочені та не анульовані
    (seller_id_doc.valid_until >= CURRENT_DATE
    AND seller_id_doc.is_revoked = FALSE)
    AS seller_id_doc_usable,

    (buyer_id_doc.valid_until >= CURRENT_DATE
    AND buyer_id_doc.is_revoked = FALSE)
    AS buyer_id_doc_usable

    FROM document_submission_card
    JOIN transfer_application
        ON document_submission_card.application_id = transfer_application.application_id
    LEFT JOIN id_document AS seller_id_doc
        ON document_submission_card.seller_id_doc_id = seller_id_doc.id_document_id
    LEFT JOIN id_document AS buyer_id_doc
        ON document_submission_card.buyer_id_doc_id = buyer_id_doc.id_document_id
    LEFT JOIN reg_certificate
        ON document_submission_card.reg_certificate_id = reg_certificate.reg_certificate_id
    LEFT JOIN sale_contract
        ON document_submission_card.sale_contract_id = sale_contract.sale_contract_id
) AS k
WHERE document_submission_card.card_id = k.card_id
AND document_submission_card.status = 'pending';

-- Перевіряємо, чи пройшла картка перевірку К1-К5
-- очікую: статус accepted
SELECT * FROM document_submission_card;


-- 5. Демонструємо роботу ROLLBACK
-- Тут вставлена транзакція Т2 з файлу 07_transaction.sql,
-- але замість COMMIT в кінці використовуємо ROLLBACK
-- Таким чином перевіряємо, чи будуть скасовані всі зміни,
-- які були зроблені під час переоформлення

BEGIN;

-- Т2.1 - блокуємо конкретний автомобіль
-- очікую: vehicle_id автомобіля VW
SELECT vehicle_id FROM vehicle
WHERE vin = 'WVWZZZ1KZ6W000001'
FOR UPDATE;

-- Т2.2 - блокуємо відкриту заяву на цей автомобіль
-- очікую: application_id нашої заяви
SELECT application_id FROM transfer_application
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND status = 'submitted'
FOR UPDATE;

-- Т2.3 - перевіряємо умови та закриваємо запис попереднього власника
-- тут був використаний ChatGPT для коригування структури коду
UPDATE ownership AS o
SET valid_to = now()
FROM transfer_application AS a
JOIN document_submission_card AS c
    ON c.application_id = a.application_id
WHERE o.vehicle_id = a.vehicle_id
AND a.vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND o.valid_to IS NULL
AND o.owner_rnokpp = a.seller_rnokpp
AND a.status = 'submitted'
AND c.status = 'accepted'
AND (
    SELECT COUNT(*) FROM id_document
    WHERE id_document_id IN (c.seller_id_doc_id, c.buyer_id_doc_id)
    AND valid_until >= CURRENT_DATE
    AND is_revoked = false
) = 2;

-- Т2.4 - додаємо нового власника
INSERT INTO ownership (vehicle_id, owner_rnokpp, application_id, valid_from)
SELECT a.vehicle_id, a.buyer_rnokpp, a.application_id, now()
FROM transfer_application AS a
JOIN ownership AS o
    ON o.vehicle_id = a.vehicle_id
WHERE a.vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND a.status = 'submitted'
AND o.owner_rnokpp = a.seller_rnokpp
AND o.valid_to = now();

-- Т2.5 - змінюємо статус заяви на completed
UPDATE transfer_application AS a
SET status = 'completed'
WHERE a.vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND a.status = 'submitted'
AND EXISTS (
    SELECT 1 FROM ownership
    WHERE application_id = a.application_id
    AND owner_rnokpp = a.buyer_rnokpp
    AND valid_from = now()
    AND valid_to IS NULL
);

-- Т2.6 - записуємо зміну статусу в журнал
INSERT INTO application_status_log (application_id, old_status, new_status)
SELECT a.application_id, 'submitted', 'completed'
FROM transfer_application AS a
JOIN ownership AS o
    ON o.application_id = a.application_id
WHERE a.vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND a.status = 'completed'
AND o.valid_from = now();

-- Скасовуємо всі зміни, зроблені всередині Т2
ROLLBACK;


-- Перевіряємо, чи залишився стан БД таким самим, як до виконання Т2

-- Перевіряємо поточного власника
-- очікую: власником залишився Іван
SELECT * FROM ownership
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND valid_to IS NULL;

-- Перевіряємо статус заяви
-- очікую: статус залишився submitted
SELECT * FROM transfer_application
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
);

-- Перевіряємо журнал змін статусу заяви
-- очікую: є лише запис NULL -> submitted, запису completed немає
SELECT * FROM application_status_log
WHERE application_id = (
    SELECT application_id FROM transfer_application
    WHERE vehicle_id = (
        SELECT vehicle_id FROM vehicle
        WHERE vin = 'WVWZZZ1KZ6W000001'
    )
);


-- 6. Виконуємо успішне переоформлення
-- Тут ще раз вставлена та сама транзакція Т2 з файлу 07_transaction.sql
-- Але цього разу використовуємо COMMIT, щоб зберегти всі зміни в БД

BEGIN;

-- Т2.1 - блокуємо конкретний автомобіль
-- очікую: vehicle_id автомобіля VW
SELECT vehicle_id FROM vehicle
WHERE vin = 'WVWZZZ1KZ6W000001'
FOR UPDATE;

-- Т2.2 - блокуємо відкриту заяву на цей автомобіль
-- очікую: application_id нашої заяви
SELECT application_id FROM transfer_application
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND status = 'submitted'
FOR UPDATE;

-- Т2.3 - перевіряємо умови та закриваємо запис попереднього власника
-- тут був використаний ChatGPT для коригування структури коду
UPDATE ownership AS o
SET valid_to = now()
FROM transfer_application AS a
JOIN document_submission_card AS c
    ON c.application_id = a.application_id
WHERE o.vehicle_id = a.vehicle_id
AND a.vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND o.valid_to IS NULL
AND o.owner_rnokpp = a.seller_rnokpp
AND a.status = 'submitted'
AND c.status = 'accepted'
AND (
    SELECT COUNT(*) FROM id_document
    WHERE id_document_id IN (c.seller_id_doc_id, c.buyer_id_doc_id)
    AND valid_until >= CURRENT_DATE
    AND is_revoked = false
) = 2;

-- Т2.4 - додаємо нового власника
INSERT INTO ownership (vehicle_id, owner_rnokpp, application_id, valid_from)
SELECT a.vehicle_id, a.buyer_rnokpp, a.application_id, now()
FROM transfer_application AS a
JOIN ownership AS o
    ON o.vehicle_id = a.vehicle_id
WHERE a.vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND a.status = 'submitted'
AND o.owner_rnokpp = a.seller_rnokpp
AND o.valid_to = now();

-- Т2.5 - змінюємо статус заяви на completed
UPDATE transfer_application AS a
SET status = 'completed'
WHERE a.vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND a.status = 'submitted'
AND EXISTS (
    SELECT 1 FROM ownership
    WHERE application_id = a.application_id
    AND owner_rnokpp = a.buyer_rnokpp
    AND valid_from = now()
    AND valid_to IS NULL
);

-- Т2.6 - записуємо зміну статусу в журнал
INSERT INTO application_status_log (application_id, old_status, new_status)
SELECT a.application_id, 'submitted', 'completed'
FROM transfer_application AS a
JOIN ownership AS o
    ON o.application_id = a.application_id
WHERE a.vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND a.status = 'completed'
AND o.valid_from = now();

-- Зберігаємо всі зміни, зроблені всередині Т2
COMMIT;


-- Прибийте мене

-- 7. Перевіряємо стан БД після успішного переоформлення

-- Перевіряємо, чи змінився статус нашої заяви
-- очікую: application_id заяви та статус completed
SELECT application_id, status FROM transfer_application
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
);

-- Перевіряємо, чи змінився поточний власник автомобіля
-- очікую: Олена
SELECT * FROM ownership
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
AND valid_to IS NULL;

-- Перевіряємо історію володіння автомобілем
-- очікую: два записи
-- Іван - valid_to має значення
-- Олена - valid_to IS NULL
SELECT * FROM ownership
WHERE vehicle_id = (
    SELECT vehicle_id FROM vehicle
    WHERE vin = 'WVWZZZ1KZ6W000001'
)
ORDER BY valid_from;

-- Перевіряємо історію зміни статусу заяви
-- очікую: два записи NULL -> submitted та submitted -> completed
SELECT * FROM application_status_log
WHERE application_id = (
    SELECT application_id FROM transfer_application
    WHERE vehicle_id = (
        SELECT vehicle_id FROM vehicle
        WHERE vin = 'WVWZZZ1KZ6W000001'
    )
)
ORDER BY log_id;

-- Після виконання цього файлу власником VW Golf є Олена
-- Від цього стану БД відштовхується сценарій у файлі 08_concurrency.sql