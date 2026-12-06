# ER-діаграма

Відповідає `sql/01_schema.sql`. GitHub показує її як картинку. Також можна вставити вміст блоку в https://mermaid.live.

```mermaid
erDiagram
    person {
        varchar rnokpp PK "РНОКПП, природний ключ"
        varchar full_name
    }

    vehicle {
        integer vehicle_id PK
        char vin UK "17 символів"
        varchar brand
        varchar model
        smallint year
    }

    ownership {
        integer ownership_id PK
        integer vehicle_id FK
        varchar owner_rnokpp FK
        integer application_id FK, UK "NULL = власник до нашої системи"
        timestamptz valid_from
        timestamptz valid_to "NULL = поточний власник, один на авто (uq_vehicle_single_current_owner)"
    }

    transfer_application {
        integer application_id PK
        integer vehicle_id FK
        varchar seller_rnokpp FK "person"
        varchar buyer_rnokpp FK "person"
        varchar status "submitted / completed / rejected / withdrawn; одна submitted на авто (uq_vehicle_open_application)"
    }

    application_status_log {
        integer log_id PK
        integer application_id FK
        varchar old_status "NULL для першого запису"
        varchar new_status
        timestamptz changed_at
    }

    id_document {
        integer id_document_id PK
        varchar holder_rnokpp FK
        varchar doc_number UK
        date valid_until
        boolean is_revoked
    }

    reg_certificate {
        integer reg_certificate_id PK
        integer vehicle_id FK
        varchar cert_number UK
        date issued_at
        boolean is_revoked
    }

    sale_contract {
        integer sale_contract_id PK
        integer vehicle_id FK "яке авто в договорі"
        varchar seller_rnokpp FK "person"
        varchar buyer_rnokpp FK "person"
        varchar contract_number UK
        date signed_at
    }

    document_submission_card {
        integer card_id PK
        integer application_id FK
        integer seller_id_doc_id FK "id_document, NULL = не подано"
        integer buyer_id_doc_id FK "id_document, NULL = не подано"
        integer reg_certificate_id FK "NULL = не подано"
        integer sale_contract_id FK "NULL = не подано"
        varchar status "pending / accepted / rejected"
    }

    person ||--o{ ownership : "володіє"
    vehicle ||--o{ ownership : "історія власників"
    vehicle ||--o{ transfer_application : "предмет заяви"
    person ||--o{ transfer_application : "продавець"
    person ||--o{ transfer_application : "покупець"
    transfer_application |o--o| ownership : "створює власника"
    transfer_application ||--|{ application_status_log : "журнал статусів"
    transfer_application ||--o{ document_submission_card : "картки подання"

    person ||--o{ id_document : "має паспорт"
    vehicle ||--o{ reg_certificate : "має техпаспорт"
    vehicle ||--o{ sale_contract : "предмет договору"
    person ||--o{ sale_contract : "продавець у договорі"
    person ||--o{ sale_contract : "покупець у договорі"

    id_document |o--o{ document_submission_card : "паспорт продавця"
    id_document |o--o{ document_submission_card : "паспорт покупця"
    reg_certificate |o--o{ document_submission_card : "техпаспорт"
    sale_contract |o--o{ document_submission_card : "договір"
```
