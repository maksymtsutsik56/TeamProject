--підготовка 
INSERT INTO person (rnokpp, full_name) VALUES
    ('1111111111', 'Тест Продавець Перший'),
    ('2222222222', 'Тест Покупець Перший'),
    ('3333333333', 'Тест Продавець Другий'),
    ('4444444444', 'Тест Покупець Другий');

INSERT INTO vehicle (vin, brand, model, year) VALUES
    ('TESTV1N0000000001', 'Volkswagen', 'Golf', 2016);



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
VALUES ((SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001'), '1111111111', '1111111111');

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
    (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001'), '1111111111', '2222222222');



-- 1. Стан до
SELECT *
FROM transfer_application
WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001') AND status = 'submitted';

--одна угода

-- 2. Спроба порушення
INSERT INTO 
transfer_application (vehicle_id, seller_rnokpp, buyer_rnokpp)
VALUES ((SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001'), '3333333333', '4444444444');

-- 3. Помилка, яка має виникнути: 
-- ERROR: duplicate key value violates unique constraint "uq_vehicle_open_application"
-- DETAIL:  Key (vehicle_id)=(1) already exists

-- 4. Стан після (має бути таким самим до інсерту)
SELECT *
FROM transfer_application
WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001') AND status = 'submitted';




---------------

-- ПРАВИЛО: Л1: На одне авто лише один поточний власник
-- Очікування: 

-- 0. інсертимо потрібні данні для тесту


INSERT INTO 
ownership (vehicle_id, owner_rnokpp, application_id, valid_from, valid_to)
VALUES (
    (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001'), '1111111111', NULL, '2023-01-01', NULL);



-- 1. Стан до
SELECT *
FROM ownership
WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001');

--поточний власник

-- 2. Спроба порушення
INSERT INTO 
ownership (vehicle_id, owner_rnokpp, application_id, valid_from, valid_to)
VALUES (
    (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001'), '2222222222', NULL, '2023-01-02', NULL);

-- 3. Помилка, яка має виникнути: 
-- ERROR: duplicate key value violates unique constraint "uq_vehicle_single_current_owner"
-- DETAIL:  Key (vehicle_id)=(1) already exists

-- 4. Стан після (має бути таким самим до інсерту)
SELECT *
FROM ownership
WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTV1N0000000001');



-----------------------------
--К1-К5:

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

SELECT 
card_id,
--к1
(seller_id_doc.id_document_id IS NOT NULL AND buyer_id_doc.id_document_id IS NOT NULL AND reg_certificate.reg_certificate_id IS NOT NULL AND sale_contract.sale_contract_id IS NOT NULL) AS all_documents_present, -- true якщо всі документи присутні
--к2
(transfer_application.seller_rnokpp = seller_id_doc.holder_rnokpp) AS seller_id_doc_valid, -- true якщо документ продавця збігається із продавцем в заявці(transfer_application)
(transfer_application.buyer_rnokpp = buyer_id_doc.holder_rnokpp) AS buyer_id_doc_valid, -- true якщо документ покупця збігається із покупцем в заявці(transfer_application)
--к3
(reg_certificate.vehicle_id = transfer_application.vehicle_id AND reg_certificate.is_revoked = FALSE) AS reg_certificate_valid, -- true якщо свідоцтво про реєстрацію збігається із заявкою(transfer_application) та чинний
--к4
(sale_contract.seller_rnokpp = transfer_application.seller_rnokpp AND sale_contract.buyer_rnokpp = transfer_application.buyer_rnokpp AND sale_contract.vehicle_id = transfer_application.vehicle_id) AS sale_contract_valid, -- true якщо договір купівлі-продажу(sale_contract) збігається із заявкою(transfer_application)
--к5
(seller_id_doc.valid_until >= CURRENT_DATE AND seller_id_doc.is_revoked = FALSE) AS seller_id_doc_usable, -- true якщо документ продавця не прострочений і не анулюваний
(buyer_id_doc.valid_until >= CURRENT_DATE AND buyer_id_doc.is_revoked = FALSE) AS buyer_id_doc_usable -- true якщо документ покупця не прострочений і не анулюваний

FROM document_submission_card
JOIN transfer_application ON document_submission_card.application_id = transfer_application.application_id
LEFT JOIN id_document AS seller_id_doc ON document_submission_card.seller_id_doc_id = seller_id_doc.id_document_id -- лефт джйон бо може бути null
LEFT JOIN id_document AS buyer_id_doc ON document_submission_card.buyer_id_doc_id = buyer_id_doc.id_document_id
LEFT JOIN reg_certificate ON document_submission_card.reg_certificate_id = reg_certificate.reg_certificate_id
LEFT JOIN sale_contract ON document_submission_card.sale_contract_id = sale_contract.sale_contract_id
) AS k
WHERE document_submission_card.card_id = k.card_id
AND document_submission_card.status = 'pending';