--підготовка 
INSERT INTO person (rnokpp, full_name) VALUES
    ('1111111111', 'Тест Продавець Перший'),
    ('2222222222', 'Тест Покупець Перший'),
    ('3333333333', 'Тест Продавець Другий'),
    ('4444444444', 'Тест Покупець Другий');

INSERT INTO vehicle (vin, brand, model, year) VALUES
    ('TESTVIN0000000001', 'Volkswagen', 'Golf', 2016);



-- ПРАВИЛО: Л3: Продавець не може бути покупцем
-- Очікування: Application violation CHECk constraint chk_seller_buyer_different

-- 1. Стан до
SELECT seller_rnokpp, buyer_rnokpp 
FROM transfer_application
WHERE seller_rnokpp = buyer_rnokpp;

--дасть нічо

-- 2. Спроба порушення
INSERT INTO
transfer_application (vehicle_id, seller_rnokpp, buyer_rnokpp)
VALUES ((SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001'), '1111111111', '1111111111');

-- 3. Помилка, яка має виникнути: 
-- ERROR: new row for relation "transfer_application" violates check constraint "chk_seller_buyer_different"
-- DETAIL: Failing row contains (1, 1, 1234567890, 1234567890, submitted).

-- 4. Стан після (має бути таким самим до інсерту)
SELECT seller_rnokpp, buyer_rnokpp 
FROM transfer_application
WHERE seller_rnokpp = buyer_rnokpp;

---------------

-- ПРАВИЛО: Л2: На одне авто лише одна відкрита заява
-- Очікування: 

-- 0. інсертимо потрібні данні для тесту


INSERT INTO 
transfer_application (vehicle_id, seller_rnokpp, buyer_rnokpp)
VALUES (
    (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001'), '1111111111', '2222222222');



-- 1. Стан до
SELECT *
FROM transfer_application
WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001') AND status = 'submitted';

--одна угода

-- 2. Спроба порушення
INSERT INTO 
transfer_application (vehicle_id, seller_rnokpp, buyer_rnokpp)
VALUES ((SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001'), '3333333333', '4444444444');

-- 3. Помилка, яка має виникнути: 
-- ERROR: duplicate key value violates unique constraint "uq_vehicle_open_application"
-- DETAIL:  Key (vehicle_id)=(1) already exists

-- 4. Стан після (має бути таким самим до інсерту)
SELECT *
FROM transfer_application
WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001') AND status = 'submitted';




---------------

-- ПРАВИЛО: Л1: На одне авто лише один поточний власник
-- Очікування: 

-- 0. інсертимо потрібні данні для тесту


INSERT INTO 
ownership (vehicle_id, owner_rnokpp, application_id, valid_from, valid_to)
VALUES (
    (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001'), '1111111111', NULL, '2023-01-01', NULL);



-- 1. Стан до
SELECT *
FROM ownership
WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001');

--поточний власник

-- 2. Спроба порушення
INSERT INTO 
ownership (vehicle_id, owner_rnokpp, application_id, valid_from, valid_to)
VALUES (
    (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001'), '2222222222', NULL, '2023-01-02', NULL);

-- 3. Помилка, яка має виникнути: 
-- ERROR: duplicate key value violates unique constraint "uq_vehicle_open_application"
-- DETAIL:  Key (vehicle_id)=(1) already exists

-- 4. Стан після (має бути таким самим до інсерту)
SELECT *
FROM ownership
WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000001');
