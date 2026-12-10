# Data Integrity, Missing Values, Duplicate Handling & Consistency Guide

This document directly addresses the core risks identified in **Gate 0**, **Gate 1**, **Requirement Analysis §6**, and **SRS §2.1 (FR-10, FR-13) & §2.3 (Business Rules)**.

---

## 1. Handling Missing Values

Per SRS Business Rule 3:
> *"Missing fields shall not be treated as confirmed matches. A missing value may be ignored for that scoring component or handled according to a documented fallback rule."*

### 1.1 Database Representation Rules
1. **True `NULL` instead of fake placeholders:** Optional attributes never store dummy strings such as `"N/A"`, `"Unknown"`, `"-1"`, or `"TBD"`. Triggers (`trg_internships_before_insert` and `trg_internships_before_update`) automatically convert blank/whitespace-only optional strings (`description`, `application_url`, `external_listing_id`, `stipend_currency`) to `NULL`.
2. **Mandatory vs. Optional Fields:**
   - **Mandatory (`NOT NULL`):** `organization_id`, `role_title`, `posted_at`, `updated_at`, `record_status` (these are the minimum fields required to identify and track an internship).
   - **Optional (`NULL` allowed):** `category_id`, `location_id`, `source_id`, `external_listing_id`, `description`, `work_mode`, `duration_weeks`, `stipend_amount`, `stipend_currency`, `deadline`, `application_url`.
3. **Stipend Disambiguation:**
   - `stipend_amount IS NULL` (and `stipend_currency IS NULL`) → Stipend **undisclosed**.
   - `stipend_amount = 0.00` (with `stipend_currency = 'INR'`) → Explicitly **Unpaid**.
   - `stipend_amount > 0.00` (with valid 3-letter currency) → **Paid** monthly stipend.
4. **Filter & Ranking-Input Semantics:**
   - When a user applies a **mandatory filter** (e.g., `work_mode = 'Remote'` or `duration_weeks <= 12` or `city = 'Bengaluru'`), rows where that column is `NULL` do **not** match and are excluded (SRS Business Rule 2 & 3).
   - In `vw_internship_ranking_inputs`, explicit boolean flags (`has_skills`, `has_category`, `has_location`, `has_work_mode`, `has_duration`, `has_deadline`) tell the downstream Ranking Engine whether each of the 6 SRS ranking components has usable data or is missing (`NULL`).

---

## 2. Handling Duplicate Records (FR-13)

Gate 1 explicitly highlights duplicate listings across multiple portals/sources as a critical risk. Engine 1 enforces **three layers** of duplicate protection:

### Layer 1: Lookup-Table Canonicalization
`organizations`, `role_categories`, `locations`, `data_sources`, and `skills` each store a deterministic stored generated column (`normalized_name` or `normalized_key`) using `LOWER(TRIM(...))` with a `UNIQUE` index.
- Inserting `"Python"`, `" python "`, or `"PYTHON"` into `skills` fails cleanly with `Duplicate entry` instead of splitting skill counts across duplicate rows.
- Inserting `"Bengaluru, Karnataka, India"` twice fails cleanly at the database level.

### Layer 2: Source-Level & Exact-Listing Uniqueness on `internships`
1. **`uq_internships_source_external (source_id, external_listing_id)`:** Re-importing the same listing ID from the same data source is rejected automatically (while allowing multiple `NULL` `external_listing_id` values when sources do not supply IDs).
2. **`uq_internships_dedup (dedup_hash)`:** A `SHA-256` hash computed automatically in `BEFORE INSERT` / `BEFORE UPDATE` triggers over:
   `organization_id | LOWER(TRIM(role_title)) | COALESCE(location_id, 0) | COALESCE(work_mode, 'UNSPECIFIED') | COALESCE(deadline, 'NO_DEADLINE')`.
   - Computing `dedup_hash` in triggers (after collapsing repeated internal whitespace and trimming `role_title`) ensures `"Backend   Intern"` and `"backend intern"` produce the exact same `dedup_hash`, while preserving full InnoDB foreign key referential actions (`ON UPDATE CASCADE`, `ON DELETE SET NULL`) on `organization_id` and `location_id`.
   - Attempting to insert an exact duplicate listing raises MySQL error `1062 (ER_DUP_ENTRY)`.

### Layer 3: Cross-Source Near-Duplicate Detection Query (FR-13)
When the same opportunity appears on two different portals with slight differences (e.g., one listing omits `deadline` or lists `Hybrid` vs `NULL` work mode), `dedup_hash` intentionally allows storage so valid distinct variants aren't silently blocked, while the SQL audit query in `sql/03_search_and_retrieval_queries.sql` (Query 11) detects candidate near-duplicates sharing `(organization_id, LOWER(role_title))` across different `internship_id`s for review or deduplication before display.

### Permitted Data-Source Governance (SRS Business Rule 1 & System Constraint 3)
Both public-facing views (`vw_internship_listings` and `vw_internship_ranking_inputs`) join `data_sources` using an `INNER JOIN` with `WHERE ds.is_permitted = TRUE`. Consequently, records with `is_permitted = FALSE` **and** unattributed records with `source_id IS NULL` are never surfaced to search or ranking consumers.

---

## 3. Data Consistency & Validation Rules

### 3.1 Referential Integrity
- `internships.organization_id` → `ON DELETE RESTRICT, ON UPDATE CASCADE` (prevents orphaned internships if an organization is deleted).
- `internships.category_id`, `location_id`, `source_id` → `ON DELETE SET NULL, ON UPDATE CASCADE` (preserves internship record if a non-core lookup entry is retired).
- `internship_skills.internship_id` → `ON DELETE CASCADE` (removing an internship removes its skill links).
- `internship_skills.skill_id` → `ON DELETE RESTRICT` (prevents deleting a skill currently referenced by internships).

### 3.2 Domain & Range Validation (`CHECK` Constraints + Triggers)
1. **Non-blank required text:** `organization_name`, `category_name`, `city`, `country`, `source_name`, `skill_name`, and `role_title` reject empty or whitespace-only strings.
2. **Closed enumerations:**
   - `work_mode` ∈ `{'Remote', 'Hybrid', 'On-site'}` (or `NULL`).
   - `record_status` ∈ `{'Active', 'Expired', 'Inactive'}`.
   - `source_type` ∈ `{'Company Portal', 'Job Board', 'University Placement', 'Curated Dataset', 'Social Platform', 'Other'}`.
3. **Duration consistency:** `duration_weeks` must be `NULL` or `1..104` weeks (1 week to 2 years).
4. **Stipend & currency consistency:**
   - `stipend_amount` must be `NULL` or `>= 0`.
   - If `stipend_amount IS NOT NULL` and `stipend_currency IS NULL`, the `BEFORE INSERT`/`BEFORE UPDATE` trigger defaults `stipend_currency` to `'INR'`; if `stipend_amount IS NULL`, `stipend_currency` is forced to `NULL`. A `CHECK` constraint enforces both are `NULL` together or both non-`NULL` with a 3-letter uppercase ISO currency code (`^[A-Z]{3}$`).
5. **URL format validation:** `application_url`, `organizations.website_url`, and `data_sources.base_url` must be `NULL` or start with `http://` or `https://`.
6. **Temporal consistency:** `deadline IS NULL OR deadline >= DATE(posted_at)` prevents impossible records whose deadline precedes their posting date.
7. **Deterministic Tie-Breaking Support (SRS §2.3 & Gate 1):** `deadline` (earliest upcoming first, `NULL`s last), `updated_at` (most recently updated first), and `internship_id` (`ASC`) provide a 100% repeatable SQL sort tie-breaker when downstream ranking scores are equal.
