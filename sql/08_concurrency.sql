-- Сценарій C - конкурентне створення заяв
-- Код виконується поетапно у двох окремих сесіях!!!!!!1!!
-- Початковий стан: власником Volkswagen Das Girler є Олена
-- відкриті заяви на цей автомобіль відсутні
-- Очікувана помилка у другій сесії 23505.


-- Сесія 1
-- С1.1 - вибираємо конкретний автомобіль і блокуємо його
BEGIN;

SELECT vehicle_id FROM vehicle
WHERE vin = 'WVWZZZ1KZ6W000001'
FOR UPDATE;


-- Сесія 2
-- С2.1 - намагаємось заблокувати той самий автомобіль. Друга транзакція очікує завершення першої
BEGIN;

SELECT vehicle_id FROM vehicle
WHERE vin = 'WVWZZZ1KZ6W000001'
FOR UPDATE;


-- Сесія 1
-- С1.2 - створюємо заяву на переоформлення автомобіля
INSERT INTO transfer_application (
    vehicle_id, seller_rnokpp, buyer_rnokpp
)
VALUES (1, '3198765432', '3012345678');

-- С1.3 - записуємо створення заяви в журнал
INSERT INTO application_status_log (
    application_id, old_status, new_status
)
VALUES (
    (SELECT application_id FROM transfer_application
     WHERE vehicle_id = 1
     AND status = 'submitted'),
    NULL,
    'submitted'
);

-- С1.4 - зберігаємо зміни та звільняємо блокування
COMMIT;





-- Сесія 2
-- С2.2 - намагаємось створити другу заяву на той самий автомобіль. Отримуємо помилку через порушення правила Л2
INSERT INTO transfer_application (
    vehicle_id, seller_rnokpp, buyer_rnokpp
)
VALUES (1, '3198765432', '2987654321');

-- С2.3 - скасовуємо транзакцію
ROLLBACK;


SELECT * FROM transfer_application
WHERE vehicle_id = 1
AND status = 'submitted';