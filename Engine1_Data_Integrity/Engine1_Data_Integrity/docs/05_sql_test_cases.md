# SQL Test Cases & Expected Results — Engine 1 (Data & Integrity)

All test cases below are implemented as an executable MySQL 8.0 test procedure in [`sql/04_test_cases.sql`](../sql/04_test_cases.sql).

---

## 1. Schema, Governance & Ranking-Input Tests

| Test ID | Category | Test Scenario | Expected Result |
|---|---|---|---|
| **TC-01** | Schema | Query `information_schema.tables` for `internship_search_db`. | Exactly `7` base tables exist (`organizations`, `role_categories`, `locations`, `data_sources`, `skills`, `internships`, `internship_skills`). |
| **TC-02** | Data Governance | Query both `vw_internship_listings` and `vw_internship_ranking_inputs` for seeded unpermitted record (`id = 16`, `is_permitted = FALSE`) and a temporary `source_id = NULL` record. | `0` rows returned across both views; both unpermitted sources and `source_id IS NULL` rows are excluded. |
| **TC-03** | Ranking Inputs | Query `vw_internship_ranking_inputs` for complete internship `#1` (Razorpay). | `1` row returned with all six availability flags (`has_skills`, `has_category`, `has_location`, `has_work_mode`, `has_duration`, `has_deadline`) equal to `1`. |
| **TC-04** | Missing Values | Query `vw_internship_ranking_inputs` for uncategorized internship `#13` (`category_id = NULL`). | `1` row returned with `category_name IS NULL` and `has_category = 0` while `has_skills = 1`. |

---

## 2. Search, Filter & Edge-Case Tests (FR-02 to FR-13)

| Test ID | Category | Test Scenario | Expected Result |
|---|---|---|---|
| **TC-05** | Search (FR-02) | Filter active listings requiring the single-character skill `'c'` (`C`). | `1` active match (`Systems Programming Intern`), confirming short technical terms are not dropped by minimum-word-length limits. |
| **TC-06** | Combined Filter (FR-04) | Filter active listings where `city = 'Bengaluru'` AND `work_mode = 'Hybrid'` AND required skill = `'mysql'`. | `1` match (`Backend Engineering Intern` at `Razorpay`). |
| **TC-07** | Empty Results (FR-09) | Filter active listings where `city = 'Atlantis'`. | `0` rows returned cleanly with no SQL error. |
| **TC-08** | Missing Values | Compare unpaid record `#5` (`stipend_amount = 0.00`) vs undisclosed record `#6` (`stipend_amount IS NULL`). | Record `#5` returns `0.00`; record `#6` returns `NULL` for both `stipend_amount` and `stipend_currency`. |
| **TC-09** | Deduplication (FR-13) | Run the cross-source near-duplicate audit query across active listings. | `1` candidate pair detected (`Software Engineering Intern` at `Infosys` across `National Internship Portal` and `Curated Campus Dataset`). |

---

## 3. Negative Validation, Duplicate Prevention & Trigger Tests

| Test ID | Category | Invalid / Edge Input Tested | Expected Result |
|---|---|---|---|
| **TC-10** | Validation (FR-10) | Insert internship with blank whitespace `role_title = '   '`. | Rejected (`SQLEXCEPTION`) by `chk_internships_title_not_blank`. |
| **TC-11** | Validation | Insert internship with `duration_weeks = 200` (exceeds `1..104`). | Rejected (`SQLEXCEPTION`) by `chk_internships_duration_range`. |
| **TC-12** | Validation | Insert internship with `stipend_amount = -500.00`. | Rejected (`SQLEXCEPTION`) by `chk_internships_stipend_non_neg`. |
| **TC-13** | Validation | Insert internship with `application_url = 'ftp://invalid.example.com'`. | Rejected (`SQLEXCEPTION`) by `chk_internships_application_url`. |
| **TC-14** | Consistency | Insert internship with `posted_at = '2026-12-02 10:00:00'` and earlier `deadline = '2026-11-30'`. | Rejected (`SQLEXCEPTION`) by `chk_internships_deadline_vs_posted`. |
| **TC-15** | Deduplication | Insert skill `'  python  '` into `skills`. | Rejected (`SQLEXCEPTION`) by `uq_skills_normalized_name`. |
| **TC-16** | Deduplication (FR-13) | Insert exact duplicate of Razorpay listing with extra whitespace/casing (`'  backend   engineering   intern  '`). | Rejected (`SQLEXCEPTION`) by `uq_internships_dedup` after trigger whitespace normalization. |
| **TC-17** | Deduplication | Insert listing with existing `(source_id = 1, external_listing_id = 'RZP-2026-101')`. | Rejected (`SQLEXCEPTION`) by `uq_internships_source_external`. |
| **TC-18** | Referential Integrity | Delete `Razorpay` (`organization_id = 4`) while active internships reference it. | Rejected (`SQLEXCEPTION`) by `fk_internships_organization` (`ON DELETE RESTRICT`). |
| **TC-19** | Trigger Normalization | Insert temporary row with `role_title = '  Temp   QA   Intern  '`, `application_url = '   '`, `stipend_amount = 11000.00`, `stipend_currency = NULL`, then delete temp row. | Stored values become `Temp QA Intern`, `NULL`, and `'INR'` respectively. |

---

## 4. How to Run the Test Suite

```bash
mysql -u root -p < sql/01_create_database_and_tables.sql
mysql -u root -p < sql/02_seed_data.sql
mysql -u root -p < sql/04_test_cases.sql
```

---

## 5. Observed Verification Result (MySQL 8.0.35)

All four SQL scripts (`01_create_database_and_tables.sql`, `02_seed_data.sql`, `03_search_and_retrieval_queries.sql`, and `04_test_cases.sql`) were executed against **MySQL Community Server 8.0.35** (`InnoDB`, `utf8mb4`):
- **Total test cases executed (`TC-01` – `TC-19`):** `19`
- **Passed:** `19`
- **Failed:** `0`
