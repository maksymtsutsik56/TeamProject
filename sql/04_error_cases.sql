-- підготовчі данні
--згенерував клод

--case 1: Тестування перевірки наявності договору купівлі-продажу при подачі картки

INSERT INTO person (rnokpp, full_name) VALUES
    ('5555555555', 'Тест Продавець Кейс'),
    ('6666666666', 'Тест Покупець Кейс');

INSERT INTO vehicle (vin, brand, model, year) VALUES
    ('TESTVIN0000000002', 'BMW', 'X5', 2019);

INSERT INTO ownership (vehicle_id, owner_rnokpp, valid_from)
VALUES ((SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000002'),
        '5555555555', '2021-07-01');

INSERT INTO transfer_application (vehicle_id, seller_rnokpp, buyer_rnokpp)
VALUES ((SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000002'),
        '5555555555', '6666666666');

INSERT INTO id_document (holder_rnokpp, doc_number, valid_until) VALUES
    ('5555555555', 'ID-TEST-0005', '2030-01-01'),
    ('6666666666', 'ID-TEST-0006', '2030-01-01');

INSERT INTO reg_certificate (vehicle_id, cert_number, issued_at)
VALUES ((SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000002'),
        'CERT-TEST-0002', '2021-07-01');

-- Картка БЕЗ договору (sale_contract_id = NULL)
INSERT INTO document_submission_card
    (application_id, seller_id_doc_id, buyer_id_doc_id, reg_certificate_id, sale_contract_id)
VALUES (
    (SELECT application_id FROM transfer_application
     WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000002')
       AND status = 'submitted'),
    (SELECT id_document_id FROM id_document WHERE doc_number = 'ID-TEST-0005'),
    (SELECT id_document_id FROM id_document WHERE doc_number = 'ID-TEST-0006'),
    (SELECT reg_certificate_id FROM reg_certificate WHERE cert_number = 'CERT-TEST-0002'),
    NULL);


----- 
--Кейс А: коли невалідий договір, то він не міняє власника
--до 
select
owner_rnokpp, 
document_submission_card.status
from document_submission_card
LEFT JOIN transfer_application ON document_submission_card.application_id = transfer_application.application_id
JOIN ownership ON transfer_application.vehicle_id = ownership.vehicle_id 
WHERE ownership.valid_to IS NULL
AND transfer_application.vehicle_id = (select vehicle_id from vehicle where vin = 'TESTVIN0000000002') and transfer_application.status = 'submitted';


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


-- після 

select
owner_rnokpp, 
document_submission_card.status
from document_submission_card
LEFT JOIN transfer_application ON document_submission_card.application_id = transfer_application.application_id
JOIN ownership ON transfer_application.vehicle_id = ownership.vehicle_id 
WHERE ownership.valid_to IS NULL
AND transfer_application.vehicle_id = (select vehicle_id from vehicle where vin = 'TESTVIN0000000002') and transfer_application.status = 'submitted';


-------------------

--кейс D: відкликана заява
--до 
-- очікую: 5555555555, submitted
select
owner_rnokpp, 
transfer_application.status
from transfer_application
JOIN ownership ON transfer_application.vehicle_id = ownership.vehicle_id 
WHERE ownership.valid_to IS NULL
AND transfer_application.vehicle_id = (select vehicle_id from vehicle where vin = 'TESTVIN0000000002');


--

BEGIN ;
    UPDATE transfer_application 
    SET status = 'withdrawn'
    WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000002')
    AND status = 'submitted';
    INSERT INTO application_status_log (application_id, old_status, new_status)
    VALUES(
    (SELECT application_id
     FROM transfer_application
     WHERE vehicle_id = (SELECT vehicle_id FROM vehicle WHERE vin = 'TESTVIN0000000002')
), 'submitted', 'withdrawn');
END;


-- після
SELECT + -- очікую: 5555555555, withdrawn
select
owner_rnokpp, 
transfer_application.status
from transfer_application
JOIN ownership ON transfer_application.vehicle_id = ownership.vehicle_id 
WHERE ownership.valid_to IS NULL
AND transfer_application.vehicle_id = (select vehicle_id from vehicle where vin = 'TESTVIN0000000002');

