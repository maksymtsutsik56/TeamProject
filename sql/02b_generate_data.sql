-- Запустити один раз після 02_data_or_generator.sql.
BEGIN;
SET LOCAL TIME ZONE 'UTC';

DO $$
DECLARE
    tax_id text;
    new_vehicle_id integer;
BEGIN
    FOR n IN 1..48 LOOP
        tax_id := (9000000000 + n)::text;
        INSERT INTO person (rnokpp, full_name)
        VALUES (tax_id, CASE n
            WHEN 1 THEN 'Анна Тестова'
            WHEN 2 THEN 'Богдан Тестовий'
            WHEN 3 THEN 'Віра Тестова'
            WHEN 4 THEN 'Данило Тестовий'
            ELSE 'Учасник ' || n
        END);
        INSERT INTO id_document (holder_rnokpp, doc_number, valid_until)
        VALUES (tax_id, 'TST-ID-' || tax_id, '2030-12-31');

        INSERT INTO vehicle (vin, brand, model, year)
        VALUES ('TST' || lpad(n::text, 14, '0'), 'Skoda', 'Fabia', 2018)
        RETURNING vehicle_id INTO new_vehicle_id;
        INSERT INTO ownership (vehicle_id, owner_rnokpp, valid_from)
        VALUES (new_vehicle_id, tax_id, '2025-01-01');
        INSERT INTO reg_certificate (vehicle_id, cert_number, issued_at)
        VALUES (new_vehicle_id, 'TST-REG-' || n, '2025-01-01');
    END LOOP;
END $$;

DO $$
DECLARE
    event record;
    car_id integer;
    seller text;
    buyer text;
    app_id integer;
    contract_id integer;
    decision_at timestamptz;
BEGIN
    FOR event IN
        SELECT * FROM (VALUES
            (1, 2, DATE '2026-03-01', 'completed'),
            (1, 3, DATE '2026-03-04', 'withdrawn'),
            (2, 3, DATE '2026-03-06', 'completed'),
            (2, 1, DATE '2026-03-12', 'completed'),
            (3, 4, DATE '2026-03-14', 'rejected'), -- Бракує договору
            (4, 1, DATE '2026-03-20', 'submitted')
        ) AS events(car_no, buyer_no, filed_on, outcome)
        ORDER BY filed_on
    LOOP
        SELECT v.vehicle_id, o.owner_rnokpp INTO STRICT car_id, seller
        FROM vehicle v JOIN ownership o USING (vehicle_id)
        WHERE v.vin = 'TST' || lpad(event.car_no::text, 14, '0') AND o.valid_to IS NULL;
        buyer := (9000000000 + event.buyer_no)::text;
        decision_at := event.filed_on + INTERVAL '12 hours';

        INSERT INTO transfer_application (vehicle_id, seller_rnokpp, buyer_rnokpp, status)
        VALUES (car_id, seller, buyer, event.outcome) RETURNING application_id INTO app_id;
        INSERT INTO application_status_log (application_id, old_status, new_status, changed_at)
        VALUES (app_id, NULL, 'submitted', event.filed_on);
        IF event.outcome <> 'submitted' THEN
            INSERT INTO application_status_log (application_id, old_status, new_status, changed_at)
            VALUES (app_id, 'submitted', event.outcome, decision_at);
        END IF;

        contract_id := NULL;
        IF event.outcome <> 'rejected' THEN
            INSERT INTO sale_contract (vehicle_id, seller_rnokpp, buyer_rnokpp, contract_number, signed_at)
            VALUES (car_id, seller, buyer, 'TST-SALE-' || app_id, event.filed_on)
            RETURNING sale_contract_id INTO contract_id;
        END IF;
        INSERT INTO document_submission_card
            (application_id, seller_id_doc_id, buyer_id_doc_id, reg_certificate_id, sale_contract_id, status)
        VALUES (app_id,
            (SELECT id_document_id FROM id_document WHERE doc_number = 'TST-ID-' || seller),
            (SELECT id_document_id FROM id_document WHERE doc_number = 'TST-ID-' || buyer),
            (SELECT reg_certificate_id FROM reg_certificate WHERE cert_number = 'TST-REG-' || event.car_no),
            contract_id, CASE event.outcome WHEN 'completed' THEN 'accepted'
                                            WHEN 'rejected' THEN 'rejected' ELSE 'pending' END);

        IF event.outcome = 'completed' THEN
            UPDATE ownership SET valid_to = decision_at
            WHERE vehicle_id = car_id AND valid_to IS NULL;
            INSERT INTO ownership (vehicle_id, owner_rnokpp, application_id, valid_from)
            VALUES (car_id, buyer, app_id, decision_at);
        END IF;
    END LOOP;
END $$;
COMMIT;
