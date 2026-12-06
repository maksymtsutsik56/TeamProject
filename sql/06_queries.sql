-- Поточний власник за VIN
SELECT v.vin, p.full_name AS current_owner
FROM vehicle v
JOIN ownership o USING (vehicle_id)
JOIN person p ON p.rnokpp = o.owner_rnokpp
WHERE v.vin = 'TST00000000000001' AND o.valid_to IS NULL;

-- Завершені передачі за VIN, по рядку на передачу
SELECT o.valid_from AS transferred_at, a.application_id,
       seller.full_name AS seller, buyer.full_name AS buyer
FROM vehicle v
JOIN ownership o USING (vehicle_id)
JOIN transfer_application a ON a.application_id = o.application_id
JOIN person seller ON seller.rnokpp = a.seller_rnokpp
JOIN person buyer ON buyer.rnokpp = o.owner_rnokpp
WHERE v.vin = 'TST00000000000001' AND a.status = 'completed'
ORDER BY o.valid_from, a.application_id;

-- Відкриті заяви без прийнятого пакета документів
SELECT a.application_id, v.vin
FROM transfer_application a
JOIN vehicle v USING (vehicle_id)
WHERE a.status = 'submitted' AND NOT EXISTS (
    SELECT 1 FROM document_submission_card c
    WHERE c.application_id = a.application_id AND c.status = 'accepted'
)
ORDER BY a.application_id;

-- Кількість заяв за підсумковим статусом за березень 2026 (UTC)
SELECT new_status, count(DISTINCT application_id) AS applications
FROM application_status_log
WHERE changed_at >= TIMESTAMPTZ '2026-03-01 00:00+00'
  AND changed_at <  TIMESTAMPTZ '2026-04-01 00:00+00'
  AND new_status IN ('completed', 'rejected', 'withdrawn')
GROUP BY new_status
ORDER BY new_status;
