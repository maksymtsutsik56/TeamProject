-- Малий початковий набір даних: стан реєстру до будь-яких заяв.
-- Запускати в чистій БД після 01_schema.sql.
-- ID генеруються автоматично (GENERATED ALWAYS), тому зв'язки шукаються за VIN і номерами документів.

INSERT INTO person (rnokpp, full_name) VALUES
    ('3012345678', 'Іван Петренко'),
    ('3198765432', 'Олена Коваль'),
    ('2987654321', 'Петро Сидоренко');

INSERT INTO vehicle (vin, brand, model, year) VALUES
    ('WVWZZZ1KZ6W000001', 'Volkswagen', 'Golf', 2016),
    ('WBAFR71000LX00002', 'BMW', 'X5', 2019);

-- Поточні власники: valid_to IS NULL, application_id NULL (власність набута до системи).
INSERT INTO ownership (vehicle_id, owner_rnokpp, valid_from) VALUES
    ((SELECT vehicle_id FROM vehicle WHERE vin = 'WVWZZZ1KZ6W000001'), '3012345678', '2020-03-15'),
    ((SELECT vehicle_id FROM vehicle WHERE vin = 'WBAFR71000LX00002'), '2987654321', '2021-07-01');

-- Паспорт Петра спливає 2026-12-20: потрібен для сценарію B.
INSERT INTO id_document (holder_rnokpp, doc_number, valid_until) VALUES
    ('3012345678', 'ID-000123456', '2030-05-01'),
    ('3198765432', 'ID-000654321', '2028-11-20'),
    ('2987654321', 'ID-000777888', '2026-12-20');

INSERT INTO reg_certificate (vehicle_id, cert_number, issued_at) VALUES
    ((SELECT vehicle_id FROM vehicle WHERE vin = 'WVWZZZ1KZ6W000001'), 'CXX123456', '2020-03-15'),
    ((SELECT vehicle_id FROM vehicle WHERE vin = 'WBAFR71000LX00002'), 'CXX777000', '2021-07-01');
