-- Цей файл запускається на окремій чистій БД після файлів 01 та 02.
-- Повний сценарій переоформлення з COMMIT та ROLLBACK знаходиться в 03_process_success.sql.
-- Після виконання 03 власником VW вже є Олена, тому Т1 з цього файлу не виконається

-- Т1 - створеня заяви та переоформлення

BEGIN;

-- Т1.1 - вибираємо конкретний автомобіль і блокуємо строку автомобіля
SELECT vehicle_id FROM vehicle
WHERE vin = 'WVWZZZ1KZ6W000001'
FOR UPDATE;

-- Т1.2 - перевіряємо чи продавець це власник автомобілю та створюємо заяву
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




-- T2 - завершення переоформлення

BEGIN;

-- Т2.1 - блокуємо конкретний автомобіль
SELECT vehicle_id FROM vehicle
WHERE vin = 'WVWZZZ1KZ6W000001'
FOR UPDATE;

-- Т2.2 - блокуємо відкриту заяву на цей конкретний автомобіль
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

-- прибийте мене яке воно довге виходить жесть кудааааааа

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

COMMIT;

