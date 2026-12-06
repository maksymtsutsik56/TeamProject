BEGIN ISOLATION LEVEL REPEATABLE READ;
ANALYZE vehicle, ownership, transfer_application, person;

SELECT (SELECT count(*) FROM vehicle) AS vehicles,
       (SELECT count(*) FROM ownership) AS ownership_periods,
       (SELECT count(*) FROM transfer_application) AS applications;

EXPLAIN (ANALYZE, BUFFERS)
SELECT v.vin, p.full_name AS current_owner
FROM vehicle v
JOIN ownership o USING (vehicle_id)
JOIN person p ON p.rnokpp = o.owner_rnokpp
WHERE v.vin = 'TST00000000000001' AND o.valid_to IS NULL;

CREATE TEMP VIEW car_history AS
SELECT o.valid_from AS transferred_at, a.application_id,
       seller.full_name AS seller, buyer.full_name AS buyer
FROM vehicle v
JOIN ownership o USING (vehicle_id)
JOIN transfer_application a ON a.application_id = o.application_id
JOIN person seller ON seller.rnokpp = a.seller_rnokpp
JOIN person buyer ON buyer.rnokpp = o.owner_rnokpp
WHERE v.vin = 'TST00000000000001' AND a.status = 'completed'
ORDER BY o.valid_from, a.application_id;

-- Перед кожним заміром виконуємо запит один раз.
CREATE TEMP TABLE before_index AS TABLE car_history;
EXPLAIN (ANALYZE, BUFFERS) TABLE car_history;

CREATE INDEX idx_ownership_vehicle_from ON ownership (vehicle_id, valid_from);

CREATE TEMP TABLE after_index AS TABLE car_history;
EXPLAIN (ANALYZE, BUFFERS) TABLE car_history;
SELECT pg_relation_size('idx_ownership_vehicle_from') AS index_bytes;

WITH differences AS (
    (TABLE before_index EXCEPT ALL TABLE after_index)
    UNION ALL
    (TABLE after_index EXCEPT ALL TABLE before_index)
)
SELECT NOT EXISTS (SELECT 1 FROM differences) AS same_results;
ROLLBACK;
