CREATE TABLE person (
    rnokpp VARCHAR(10) PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,

    CONSTRAINT chk_person_rnokpp_format CHECK (rnokpp ~ '^[0-9]{10}$')
);

CREATE TABLE vehicle (
    vehicle_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vin CHAR(17) NOT NULL UNIQUE,
    brand VARCHAR(40) NOT NULL,
    model VARCHAR(40) NOT NULL,
    year SMALLINT NOT NULL,

    CONSTRAINT chk_vehicle_vin_format CHECK (vin ~ '^[A-HJ-NPR-Z0-9]{17}$'),
    CONSTRAINT chk_vehicle_year CHECK (year BETWEEN 1900 AND 2027)
);

	CREATE TABLE transfer_application (
    application_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vehicle_id INTEGER NOT NULL REFERENCES vehicle (vehicle_id),
    seller_rnokpp VARCHAR(10) NOT NULL REFERENCES person (rnokpp) ON UPDATE CASCADE,
    buyer_rnokpp VARCHAR(10) NOT NULL REFERENCES person (rnokpp) ON UPDATE CASCADE,
    status VARCHAR(20) NOT NULL DEFAULT 'submitted',

    CONSTRAINT chk_application_status CHECK (status IN ('submitted', 'completed', 'rejected', 'withdrawn'))
);

CREATE TABLE ownership (
    ownership_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vehicle_id INTEGER NOT NULL REFERENCES vehicle (vehicle_id),
    owner_rnokpp VARCHAR(10) NOT NULL REFERENCES person (rnokpp) ON UPDATE CASCADE,
    application_id INTEGER UNIQUE REFERENCES transfer_application (application_id),
    valid_from TIMESTAMPTZ NOT NULL,
    valid_to TIMESTAMPTZ default null,

    CONSTRAINT chk_ownership_period CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE UNIQUE INDEX ux_ownership_one_current ON ownership (vehicle_id) WHERE valid_to IS NULL;

CREATE TABLE application_status_log (
    log_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    application_id INTEGER NOT NULL REFERENCES transfer_application (application_id),
    old_status VARCHAR(20),
    new_status VARCHAR(20) NOT NULL,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_log_old_status CHECK (old_status IN ('submitted', 'completed', 'rejected', 'withdrawn')),
    CONSTRAINT chk_log_new_status CHECK (new_status IN ('submitted', 'completed', 'rejected', 'withdrawn')),
    CONSTRAINT chk_log_status_changed CHECK (old_status IS DISTINCT FROM new_status)
);

CREATE TABLE id_document (
    id_document_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    holder_rnokpp VARCHAR(10) NOT NULL REFERENCES person (rnokpp) ON UPDATE CASCADE,
    doc_number VARCHAR(20) NOT NULL UNIQUE,
    valid_until DATE NOT NULL,
    is_revoked BOOLEAN NOT NULL DEFAULT false
);

CREATE TABLE reg_certificate (
    reg_certificate_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vehicle_id INTEGER NOT NULL REFERENCES vehicle (vehicle_id),
    cert_number VARCHAR(20) NOT NULL UNIQUE,
    issued_at DATE NOT NULL,
    is_revoked BOOLEAN NOT NULL DEFAULT false
);

CREATE TABLE sale_contract (
    sale_contract_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    vehicle_id INTEGER NOT NULL REFERENCES vehicle (vehicle_id),
    seller_rnokpp VARCHAR(10) NOT NULL REFERENCES person (rnokpp) ON UPDATE CASCADE,
    buyer_rnokpp VARCHAR(10) NOT NULL REFERENCES person (rnokpp) ON UPDATE CASCADE,
    contract_number VARCHAR(20) NOT NULL UNIQUE,
    signed_at DATE NOT NULL
);

CREATE TABLE document_submission_card (
    card_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    application_id INTEGER NOT NULL REFERENCES transfer_application (application_id),
    seller_id_doc_id INTEGER REFERENCES id_document (id_document_id),
    buyer_id_doc_id INTEGER REFERENCES id_document (id_document_id),
    reg_certificate_id INTEGER REFERENCES reg_certificate (reg_certificate_id),
    sale_contract_id INTEGER REFERENCES sale_contract (sale_contract_id),
    status VARCHAR(20) NOT NULL DEFAULT 'pending',

    CONSTRAINT chk_card_status CHECK (status IN ('pending', 'accepted', 'rejected'))
);

--Бізнкс правила


--Л3: Продавець не може бути покупцем
--просто перевіряємо в таблциі transfer_application, що власник і покупець не одна і та ж особа
ALTER TABLE transfer_application --alter змінює структуру таблиці не чіпаючи у ній данній
    ADD CONSTRAINT chk_seller_buyer_different CHECK (seller_rnokpp != buyer_rnokpp); 

--Л2: На одне авто лише одна відкрита заява
-- перевіряємо щоб у transfer_application не було більше однієї заявки на одне авто(vehicle_id) зі статусом 'submitted'

CREATE UNIQUE INDEX uq_vehicle_open_application -- частаоквий унікальний індекс  
ON transfer_application (vehicle_id)
WHERE status = 'submitted';

--Л1: На одне авто лише один поточний власник
--Перевіряємо щоб у таблці ownership не було одного і тоого самого володіння на машину із одним 

CREATE UNIQUE INDEX uq_vehicle_single_current_owner
ON ownership (vehicle_id)
WHERE valid_to IS NULL; -- у поточних власників він завжди NULL