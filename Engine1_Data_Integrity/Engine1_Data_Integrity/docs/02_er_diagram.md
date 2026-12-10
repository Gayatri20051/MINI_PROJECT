# Entity-Relationship (ER) Diagram — Engine 1 (Data & Integrity)

**Database:** `internship_search_db` (MySQL 8.0, InnoDB, `utf8mb4`)

---

## 1. Visual ER Diagram

![Entity-Relationship Diagram — Internship Openings Search & Ranking System](./er_diagram.png)

- High-resolution image: [`er_diagram.png`](./er_diagram.png)
- Printable vector PDF (A3): [`er_diagram.pdf`](./er_diagram.pdf)

---

## 2. Mermaid Source Code

```mermaid
erDiagram
    ORGANIZATIONS ||--o{ INTERNSHIPS : "offers (1:N)"
    ROLE_CATEGORIES ||--o{ INTERNSHIPS : "classifies (1:N, optional)"
    LOCATIONS ||--o{ INTERNSHIPS : "located_at (1:N, optional)"
    DATA_SOURCES ||--o{ INTERNSHIPS : "supplies (1:N, optional)"
    INTERNSHIPS ||--o{ INTERNSHIP_SKILLS : "requires (1:N)"
    SKILLS ||--o{ INTERNSHIP_SKILLS : "tagged_in (1:N)"
    INTERNSHIPS }o..o{ SKILLS : "requires_skills (M:N via internship_skills)"

    ORGANIZATIONS {
        INT_UNSIGNED organization_id PK
        VARCHAR_150 organization_name
        VARCHAR_150 normalized_name UK
        VARCHAR_500 website_url
        TIMESTAMP created_at
        TIMESTAMP updated_at
    }

    ROLE_CATEGORIES {
        INT_UNSIGNED category_id PK
        VARCHAR_100 category_name
        VARCHAR_100 normalized_name UK
        VARCHAR_255 description
        TIMESTAMP created_at
    }

    LOCATIONS {
        INT_UNSIGNED location_id PK
        VARCHAR_100 city
        VARCHAR_100 state
        VARCHAR_100 country
        VARCHAR_310 normalized_key UK
        TIMESTAMP created_at
    }

    DATA_SOURCES {
        INT_UNSIGNED source_id PK
        VARCHAR_120 source_name
        VARCHAR_120 normalized_name UK
        ENUM source_type
        VARCHAR_500 base_url
        BOOLEAN is_permitted
        TIMESTAMP created_at
    }

    INTERNSHIPS {
        INT_UNSIGNED internship_id PK
        INT_UNSIGNED organization_id FK
        INT_UNSIGNED category_id FK
        INT_UNSIGNED location_id FK
        INT_UNSIGNED source_id FK
        VARCHAR_120 external_listing_id
        VARCHAR_180 role_title
        TEXT description
        ENUM work_mode
        SMALLINT_UNSIGNED duration_weeks
        DECIMAL_10_2 stipend_amount
        CHAR_3 stipend_currency
        DATE deadline
        VARCHAR_500 application_url
        DATETIME posted_at
        DATETIME updated_at
        ENUM record_status
        CHAR_64 dedup_hash UK
    }

    SKILLS {
        INT_UNSIGNED skill_id PK
        VARCHAR_80 skill_name
        VARCHAR_80 normalized_name UK
        TIMESTAMP created_at
    }

    INTERNSHIP_SKILLS {
        INT_UNSIGNED internship_id PK,FK
        INT_UNSIGNED skill_id PK,FK
        BOOLEAN is_required
    }
```

---

## 3. Cardinality & Participation Summary

| Relationship | Cardinality | Participation & Referential Action |
|---|---|---|
| `organizations` → `internships` | **1 : N** | Mandatory (`organization_id NOT NULL`). An organization can offer many internships; `ON DELETE RESTRICT`, `ON UPDATE CASCADE`. |
| `role_categories` → `internships` | **1 : N** | Optional (`category_id NULL`). Supports missing category data cleanly; `ON DELETE SET NULL`, `ON UPDATE CASCADE`. |
| `locations` → `internships` | **1 : N** | Optional (`location_id NULL`). Supports Remote/unspecified-location listings; `ON DELETE SET NULL`, `ON UPDATE CASCADE`. |
| `data_sources` → `internships` | **1 : N** | Optional (`source_id NULL`). Tracks SRS "Configured Data Source"; `ON DELETE SET NULL`, `ON UPDATE CASCADE`. |
| `internships` ↔ `skills` (via `internship_skills`) | **M : N** | Resolved via composite PK `(internship_id, skill_id)`. Deleting an internship cascades to `internship_skills` (`ON DELETE CASCADE`); deleting an in-use skill is blocked (`ON DELETE RESTRICT`). |

---

## 4. Normalization Verification

- **1NF (First Normal Form):** All attributes are atomic; multi-valued `skills` are decomposed into `skills` + `internship_skills`; composite `location` is decomposed into `city`, `state`, `country`.
- **2NF (Second Normal Form):** All single-column PK tables satisfy 2NF automatically; in the composite-PK table `internship_skills (internship_id, skill_id)`, `is_required` depends on the entire `(internship_id, skill_id)` key.
- **3NF / BCNF (Third / Boyce-Codd Normal Form):** No non-key attribute depends on another non-key attribute (`organization_name` and `website_url` live in `organizations`, `category_name` lives in `role_categories`, `city/state/country` live in `locations`, `source_name/source_type` live in `data_sources`, `skill_name` lives in `skills`). Lookup-table canonicalization keys (`normalized_name`, `normalized_key`) are deterministic stored generated columns, while `internships.dedup_hash` is computed automatically by `BEFORE INSERT` / `BEFORE UPDATE` triggers to enforce `UNIQUE` duplicate prevention alongside InnoDB `ON DELETE SET NULL` / `ON UPDATE CASCADE` foreign keys.
