# Complete Data Dictionary — `internship_search_db`

**Engine:** MySQL 8.0 (`InnoDB`, `utf8mb4`, `utf8mb4_0900_ai_ci`)  
**Total Base Tables:** 7  
**Views:** 2 (`vw_internship_listings`, `vw_internship_ranking_inputs`)

---

## Table 1: `organizations`
Stores distinct organizations offering internship openings.

| Column | Data Type | Null | Key | Default | Constraints / Validation Rules | Description |
|---|---|---|---|---|---|---|
| `organization_id` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Positive surrogate key | Unique identifier for the organization. |
| `organization_name` | `VARCHAR(150)` | NO | — | — | `CHAR_LENGTH(TRIM(organization_name)) > 0` | Official display name of the organization. |
| `normalized_name` | `VARCHAR(150)` | NO | UK | Generated Stored | `LOWER(TRIM(organization_name))`; `UNIQUE` | Canonical lowercase trimmed name preventing duplicate organizations (`Infosys` vs `infosys`). |
| `website_url` | `VARCHAR(500)` | YES | — | `NULL` | `NULL` or matches `^https?://.+` | Optional organization career or homepage URL. |
| `created_at` | `TIMESTAMP` | NO | — | `CURRENT_TIMESTAMP` | Auto-managed | Record creation timestamp. |
| `updated_at` | `TIMESTAMP` | NO | — | `CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP` | Auto-managed | Last update timestamp. |

**Indexes:** `PRIMARY (organization_id)`, `UNIQUE uq_organizations_normalized_name (normalized_name)`, `FULLTEXT ftx_organizations_name (organization_name)`.

---

## Table 2: `role_categories`
Stores controlled role categories supporting consistent filtering and Ranking Factor #2 (`Role/category match`, 20%).

| Column | Data Type | Null | Key | Default | Constraints / Validation Rules | Description |
|---|---|---|---|---|---|---|
| `category_id` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Positive surrogate key | Unique identifier for the role category. |
| `category_name` | `VARCHAR(100)` | NO | — | — | `CHAR_LENGTH(TRIM(category_name)) > 0` | Standardized category label (e.g., `Software Development`, `Data Science & Analytics`). |
| `normalized_name` | `VARCHAR(100)` | NO | UK | Generated Stored | `LOWER(TRIM(category_name))`; `UNIQUE` | Prevents case/whitespace duplicate categories. |
| `description` | `VARCHAR(255)` | YES | — | `NULL` | Optional text | Short description of roles grouped in this category. |
| `created_at` | `TIMESTAMP` | NO | — | `CURRENT_TIMESTAMP` | Auto-managed | Record creation timestamp. |

**Indexes:** `PRIMARY (category_id)`, `UNIQUE uq_role_categories_normalized_name (normalized_name)`.

---

## Table 3: `locations`
Stores normalized geographic locations supporting location filtering (FR-03) and Ranking Factor #3 (`Location match`, 15%).

| Column | Data Type | Null | Key | Default | Constraints / Validation Rules | Description |
|---|---|---|---|---|---|---|
| `location_id` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Positive surrogate key | Unique identifier for the geographic location. |
| `city` | `VARCHAR(100)` | NO | — | — | `CHAR_LENGTH(TRIM(city)) > 0` | City name (e.g., `Bengaluru`, `Hubballi`, `Hyderabad`). |
| `state` | `VARCHAR(100)` | YES | — | `NULL` | Optional state/province | State or region name (e.g., `Karnataka`). |
| `country` | `VARCHAR(100)` | NO | — | `'India'` | `CHAR_LENGTH(TRIM(country)) > 0` | Country name. |
| `normalized_key` | `VARCHAR(310)` | NO | UK | Generated Stored | `CONCAT(LOWER(TRIM(city)), '\|', LOWER(TRIM(COALESCE(state, ''))), '\|', LOWER(TRIM(country)))`; `UNIQUE` | Composite canonical key preventing duplicate city/state/country rows. |
| `created_at` | `TIMESTAMP` | NO | — | `CURRENT_TIMESTAMP` | Auto-managed | Record creation timestamp. |

**Indexes:** `PRIMARY (location_id)`, `UNIQUE uq_locations_normalized_key (normalized_key)`, `INDEX idx_locations_city_country (city, country)`.

---

## Table 4: `data_sources`
Stores configured external or internal sources supplying internship records (SRS System Architecture, DFD Level 0, FR-12).

| Column | Data Type | Null | Key | Default | Constraints / Validation Rules | Description |
|---|---|---|---|---|---|---|
| `source_id` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Positive surrogate key | Unique identifier for the data source. |
| `source_name` | `VARCHAR(120)` | NO | — | — | `CHAR_LENGTH(TRIM(source_name)) > 0` | Name of the configured source (e.g., `Company Career Portal`, `University Placement Cell`). |
| `normalized_name` | `VARCHAR(120)` | NO | UK | Generated Stored | `LOWER(TRIM(source_name))`; `UNIQUE` | Canonical key preventing duplicate source names. |
| `source_type` | `ENUM` | NO | — | `'Other'` | `'Company Portal'`, `'Job Board'`, `'University Placement'`, `'Curated Dataset'`, `'Social Platform'`, `'Other'` | Classification of the listing source. |
| `base_url` | `VARCHAR(500)` | YES | — | `NULL` | `NULL` or matches `^https?://.+` | Optional root URL of the provider. |
| `is_permitted` | `BOOLEAN` | NO | — | `TRUE` | `0` or `1` | Tracks SRS constraint that only permitted data sources may be ingested/displayed. |
| `created_at` | `TIMESTAMP` | NO | — | `CURRENT_TIMESTAMP` | Auto-managed | Record creation timestamp. |

**Indexes:** `PRIMARY (source_id)`, `UNIQUE uq_data_sources_normalized_name (normalized_name)`.

---

## Table 5: `skills`
Normalized catalog of skills required across internships (FR-01, FR-03, Ranking Factor #1 `Skill match` 40%).

| Column | Data Type | Null | Key | Default | Constraints / Validation Rules | Description |
|---|---|---|---|---|---|---|
| `skill_id` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Positive surrogate key | Unique identifier for the skill. |
| `skill_name` | `VARCHAR(80)` | NO | — | — | `CHAR_LENGTH(TRIM(skill_name)) > 0` | Display name of the skill (e.g., `Python`, `MySQL`, `React`, `SQL`). |
| `normalized_name` | `VARCHAR(80)` | NO | UK | Generated Stored | `LOWER(TRIM(skill_name))`; `UNIQUE` | Prevents duplicate skill entries differing only in case/whitespace. |
| `created_at` | `TIMESTAMP` | NO | — | `CURRENT_TIMESTAMP` | Auto-managed | Record creation timestamp. |

**Indexes:** `PRIMARY (skill_id)`, `UNIQUE uq_skills_normalized_name (normalized_name)`.

---

## Table 6: `internships`
Core entity storing each internship opening and linking all normalized dimensions and ranking inputs.

| Column | Data Type | Null | Key | Default | Constraints / Validation Rules | Description |
|---|---|---|---|---|---|---|
| `internship_id` | `INT UNSIGNED` | NO | PK | `AUTO_INCREMENT` | Positive surrogate key | Unique internship listing identifier. |
| `organization_id` | `INT UNSIGNED` | NO | FK | — | `REFERENCES organizations(organization_id) ON UPDATE CASCADE ON DELETE RESTRICT` | Offering organization (mandatory). |
| `category_id` | `INT UNSIGNED` | YES | FK | `NULL` | `REFERENCES role_categories(category_id) ON UPDATE CASCADE ON DELETE SET NULL` | Normalized role category (`NULL` if unclassified). Ranking Factor #2 input. |
| `location_id` | `INT UNSIGNED` | YES | FK | `NULL` | `REFERENCES locations(location_id) ON UPDATE CASCADE ON DELETE SET NULL` | Geographic location (`NULL` if unspecified or purely remote). Ranking Factor #3 input. |
| `source_id` | `INT UNSIGNED` | YES | FK | `NULL` | `REFERENCES data_sources(source_id) ON UPDATE CASCADE ON DELETE SET NULL` | Originating configured data source. |
| `external_listing_id` | `VARCHAR(120)` | YES | MUL | `NULL` | `UNIQUE (source_id, external_listing_id)` when non-NULL | Optional provider-specific listing ID for source-level deduplication. |
| `role_title` | `VARCHAR(180)` | NO | MUL | — | `CHAR_LENGTH(TRIM(role_title)) > 0` | Specific internship title (e.g., `Backend Development Intern`). Ranking Factor #2 input. |
| `description` | `TEXT` | YES | MUL | `NULL` | Empty string normalized to `NULL` by trigger | Detailed role description and eligibility notes. |
| `work_mode` | `ENUM` | YES | MUL | `NULL` | `'Remote'`, `'Hybrid'`, `'On-site'`, or `NULL` | Work arrangement (`NULL` if undisclosed). Ranking Factor #4 input. |
| `duration_weeks` | `SMALLINT UNSIGNED` | YES | MUL | `NULL` | `NULL` or `BETWEEN 1 AND 104` | Canonical duration in weeks (e.g., 4, 6, 8, 12, 24). Ranking Factor #5 input. |
| `stipend_amount` | `DECIMAL(10, 2)` | YES | — | `NULL` | `NULL` or `>= 0.00` | Monthly stipend (`0.00` = Unpaid, `> 0` = Paid, `NULL` = Not disclosed). |
| `stipend_currency` | `CHAR(3)` | YES | — | `NULL` | `NULL` or matches `^[A-Z]{3}$`; must match presence of `stipend_amount` | ISO-4217 currency code (e.g., `INR`, `USD`) when `stipend_amount` is known. |
| `deadline` | `DATE` | YES | MUL | `NULL` | `NULL` or `deadline >= DATE(posted_at)` | Application closing date (`NULL` if rolling/unspecified). Ranking Factor #6 input & tie-breaker. |
| `application_url` | `VARCHAR(500)` | YES | — | `NULL` | `NULL` or matches `^https?://.+` | Direct application link (FR-08). |
| `posted_at` | `DATETIME` | NO | MUL | `CURRENT_TIMESTAMP` | Cannot be `NULL` | Timestamp when the listing was posted/ingested. Ranking Factor #6 input & FR-11 sort. |
| `updated_at` | `DATETIME` | NO | — | `CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP` | Cannot be `NULL` | Last modification timestamp. Ranking Factor #6 input & SRS tie-breaker. |
| `record_status` | `ENUM` | NO | MUL | `'Active'` | `'Active'`, `'Expired'`, `'Inactive'` | Lifecycle status distinguishing searchable active openings from expired/inactive ones. |
| `dedup_hash` | `CHAR(64)` | NO | UK | Trigger-computed | `SHA2(CONCAT_WS('\|', organization_id, LOWER(TRIM(role_title)), COALESCE(location_id, 0), COALESCE(CAST(work_mode AS CHAR), 'UNSPECIFIED'), COALESCE(DATE_FORMAT(deadline, '%Y-%m-%d'), 'NO_DEADLINE')), 256)`; `UNIQUE` | Cryptographic fingerprint computed by `BEFORE INSERT` / `BEFORE UPDATE` triggers to prevent exact duplicate listings (FR-13). |

**Indexes:**
- `PRIMARY (internship_id)`
- `UNIQUE uq_internships_dedup (dedup_hash)`
- `UNIQUE uq_internships_source_external (source_id, external_listing_id)`
- `INDEX idx_internships_status_deadline (record_status, deadline)`
- `INDEX idx_internships_status_posted (record_status, posted_at)`
- `INDEX idx_internships_work_mode (work_mode)`
- `INDEX idx_internships_duration (duration_weeks)`
- `INDEX idx_internships_organization (organization_id)`
- `INDEX idx_internships_category (category_id)`
- `INDEX idx_internships_location (location_id)`
- `FULLTEXT ftx_internships_search (role_title, description)`

---

## Table 7: `internship_skills`
Associative table resolving the M:N relationship between `internships` and `skills`.

| Column | Data Type | Null | Key | Default | Constraints / Validation Rules | Description |
|---|---|---|---|---|---|---|
| `internship_id` | `INT UNSIGNED` | NO | PK, FK | — | `REFERENCES internships(internship_id) ON UPDATE CASCADE ON DELETE CASCADE` | Referenced internship. |
| `skill_id` | `INT UNSIGNED` | NO | PK, FK | — | `REFERENCES skills(skill_id) ON UPDATE CASCADE ON DELETE RESTRICT` | Referenced skill. |
| `is_required` | `BOOLEAN` | NO | — | `TRUE` | `0` or `1` | Distinguishes mandatory skills (`TRUE`) from optional/preferred skills (`FALSE`). |

**Indexes:** `PRIMARY (internship_id, skill_id)`, `INDEX idx_internship_skills_skill (skill_id, internship_id)`.

---

## Views Summary

| View Name | Purpose |
|---|---|
| `vw_internship_listings` | Denormalized read-only view joining `internships`, `organizations`, `role_categories`, `locations`, `data_sources`, and aggregated `skills_list` for FR-01 and FR-07 display. Uses `INNER JOIN data_sources` and filters strictly to permitted sources (`ds.is_permitted = TRUE`), excluding `source_id IS NULL` and `is_permitted = FALSE`. |
| `vw_internship_ranking_inputs` | Exposes active listings (`record_status = 'Active'`) from explicitly permitted sources (`ds.is_permitted = TRUE`, excluding `source_id IS NULL`) with all **6 SRS ranking input fields** (`required_skills`, `role_title`/`category_name`, `city`/`state`/`country`, `work_mode`, `duration_weeks`, `posted_at`/`updated_at`/`deadline`) plus explicit data-presence flags (`has_skills`, `has_category`, `has_location`, `has_work_mode`, `has_duration`, `has_deadline`) for downstream Ranking Engine consumption—without calculating scores. |
