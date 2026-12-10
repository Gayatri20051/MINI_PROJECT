# SRS Database Analysis — Engine 1 (Data & Integrity)

**Project:** Internship Openings Search and Ranking System (BCA V Semester Mini Project — Team 20)  
**Scope:** Engine 1 – Data & Integrity (MySQL Database Layer Only)  
**Source Documents Analyzed:**
1. `Gatee0.docx` & `Gatee1.docx` (Gate 0 & Gate 1 Assessment Sheets)
2. `RequirementAnalysis.docx` (Requirement Analysis)
3. `Synopsis.docx` (Synopsis Report)
4. Final Software Requirements Specification (SRS) Document

---

## 1. Purpose of Engine 1 in the System Architecture

In the SRS System Architecture (Section 4) and Data Flow Diagrams (DFD Level 0 & Level 1), the **DataLayer** (`Configured Data Source -> Internship Database`) is the single source of truth for internship records. Engine 1 is responsible for:
- Storing normalized, consistent, and validated internship records in MySQL.
- Preventing duplicate or malformed entries at the storage boundary.
- Providing structured SQL retrieval across all required search terms and filter attributes.
- Exposing all **six ranking input fields** cleanly so the downstream Ranking Engine can calculate rule-based relevance scores without Engine 1 embedding ranking weights or scoring logic.

---

## 2. Database-Related Requirements Extracted from the SRS & Project Docs

### 2.1 Functional Requirements Mapping

| ID | SRS Requirement | Database Responsibility (Engine 1) |
|---|---|---|
| **FR-01** | Display internship listings | Store and retrieve `role_title`, `organization`, `location`, `work_mode`, `duration_weeks`, `skills`, `deadline`, `stipend`, `description`, `application_url`, and freshness timestamps (`posted_at`, `updated_at`). Handle optional/missing fields with `NULL`. |
| **FR-02** | Keyword search | Support case-insensitive search across `role_title`, `organization_name`, `category_name`, `description`, and `skill_name` (indexed via `FULLTEXT` and `LIKE` support for short technical terms like `C`, `R`, `AI`, `ML`). |
| **FR-03** | Filter results | Support exact and range filtering on `location` (`city`, `state`, `country`), `work_mode` (`Remote`, `Hybrid`, `On-site`), `duration_weeks`, and `skills` (via `internship_skills` junction table). |
| **FR-04** | Combine search conditions | Provide composable SQL `WHERE` predicates combining keyword terms with multiple simultaneous filters (`AND` logic across mandatory filters). |
| **FR-05** | Rank search results | **Input Support Only:** Store and expose all six ranking input fields cleanly; ranking score calculation (`0–100`) is outside Engine 1. |
| **FR-06** | Show match information | Expose normalized attribute values and missing-value indicators (`NULL` vs present) so the Ranking/Backend layer can generate match explanations. |
| **FR-07** | View details | Provide primary-key detail query retrieving full description, stipend, deadline, application URL, data source provenance, and all associated skills. |
| **FR-08** | Open application link | Store validated `application_url` (`http://` or `https://`) as nullable `VARCHAR(500)` when available. |
| **FR-09** | Handle empty results | Ensure search queries cleanly return zero rows (`0` records) without SQL errors when criteria match nothing or filters conflict. |
| **FR-10** | Validate input | Enforce database-level integrity (`NOT NULL`, `ENUM`, `CHECK`, `FOREIGN KEY`, `UNIQUE`, triggers) against empty strings, invalid URLs, negative stipends, or out-of-range durations. |
| **FR-11** | Sort results | Support deterministic sorting options in SQL: newest first (`posted_at DESC`), earliest deadline (`deadline ASC` with `NULL`s last), and most recently updated (`updated_at DESC`). |
| **FR-12** | Maintain internship data | Model configured `data_sources` (referencing SRS Architecture & DFD Level 0) and clean CRUD-ready normalized tables without adding an unnecessary admin/auth subsystem. |
| **FR-13** | Avoid duplicate display | Enforce a deterministic `dedup_hash` `UNIQUE` constraint on `(organization, normalized title, location, work_mode, deadline)` plus `(source_id, external_listing_id)` uniqueness, and provide a near-duplicate detection query for cross-source listings. |
| **FR-14** | Responsive presentation | UI concern (outside Engine 1). |

### 2.2 Non-Functional Requirements Mapping

| ID | Quality Attribute | How Engine 1 Satisfies It |
|---|---|---|
| **NFR-02** | Performance (< 3 seconds) | B-tree indexes on `record_status`, `deadline`, `posted_at`, `work_mode`, `duration_weeks`, `category_id`, `location_id`, `organization_id`, reverse index on `internship_skills(skill_id, internship_id)`, and `FULLTEXT` indexes on text columns. |
| **NFR-03** | Reliability | Strict schema constraints prevent invalid/corrupt state from entering the database; `NULL`-safe queries never crash on missing optional fields. |
| **NFR-06** | Maintainability | 3NF/BCNF normalized schema with clear separation between DDL, seed data, search queries, and test scripts. |
| **NFR-07** | Scalability | Normalized lookup tables (`organizations`, `role_categories`, `locations`, `skills`, `data_sources`) and `INT UNSIGNED` surrogate keys scale cleanly as listings grow. |
| **NFR-09** | Consistency | Canonicalized lookups (`normalized_name`), `ENUM` domains, and deterministic tie-breaker columns (`deadline`, `updated_at`, `internship_id`). |
| **NFR-10** | Transparency | Complete data dictionary, ER diagram, and explicit missing-data/deduplication rules documented. |

### 2.3 Business Rules & Gate 0/Gate 1 Weaknesses Addressed

From **Gate 0**, **Gate 1**, **Requirement Analysis §6**, and **SRS §2.3**:
1. **Only configured data source records returned:** Modeled via `data_sources` (`is_permitted = TRUE`) and `internships.record_status = 'Active'`.
2. **Mandatory filters before ranking:** Search/filter queries isolate eligible rows before passing the six ranking inputs downstream.
3. **Missing values never treated as confirmed matches:** Optional fields (`category_id`, `location_id`, `work_mode`, `duration_weeks`, `stipend_amount`, `deadline`, `description`, `application_url`) allow `NULL` instead of placeholder strings like `"N/A"` or `"Remote"` guesses.
4. **Tie-breaking readiness:** `deadline` and `updated_at` (plus `internship_id`) are stored and indexed so equal-score ties can be broken deterministically.
5. **Duplicate records:** Identified in Gate 1 as a core risk; mitigated via `UNIQUE` constraints (`dedup_hash`, `(source_id, external_listing_id)`) and near-duplicate SQL audit queries.

---

## 3. Support for All Six SRS Ranking Input Fields

Per SRS Section 2.3 and Requirement Analysis Section 5, the six ranking factors and their Engine 1 database representation are:

| # | SRS Ranking Factor | SRS Proposed Weight | Engine 1 Database Columns / Tables |
|---|---|---|---|
| 1 | **Skill match** | 40% | `skills (skill_id, skill_name)` + `internship_skills (internship_id, skill_id, is_required)` |
| 2 | **Role/category match** | 20% | `internships.role_title` + `role_categories (category_id, category_name)` |
| 3 | **Location match** | 15% | `locations (location_id, city, state, country)` via `internships.location_id` |
| 4 | **Work mode match** | 10% | `internships.work_mode` (`ENUM('Remote', 'Hybrid', 'On-site') NULL`) |
| 5 | **Duration match** | 10% | `internships.duration_weeks` (`SMALLINT UNSIGNED NULL`) |
| 6 | **Freshness/deadline** | 5% | `internships.posted_at`, `internships.updated_at`, `internships.deadline` |

> **Boundary Note:** Engine 1 stores, validates, indexes, and retrieves these six inputs (exposed via `vw_internship_ranking_inputs`), but does **not** implement the weighted scoring formula or ranking algorithm.

---

## 4. Explicit Scope Exclusions (Why Certain Tables Are Not Included)

Per SRS Section 1.2, Section 2.3 (System Constraints), and project boundaries:
- **No user/login/authentication tables** (optional future enhancement; out of core scope).
- **No student profile or saved-preferences tables** (optional future enhancement; preferences are supplied at search time).
- **No application submission / tracking tables** (the system only opens an external `application_url` if available; automated applications are out of scope).
- **No admin dashboard workflow tables** beyond lightweight `data_sources` provenance.

---

## 5. Normalization Justification (Why 7 Tables Instead of a 4-Table Prototype)

A minimal 4-table design (`organizations`, `internships`, `skills`, `internship_skills`) would leave `role_category`, `location`, and `data_source` as unnormalized free-text strings on `internships`, causing:
- **Inconsistent spelling anomalies** (e.g., `"Bangalore"` vs `"Bengaluru"`, `"Web Dev"` vs `"Web Development"`), directly harming filter accuracy and Ranking Factors #2 and #3.
- **Update anomalies** when renaming a category, city/state, or source name across hundreds of rows.
- **Violations of 3NF** where `state` and `country` transitively depend on `city` inside `internships`.

Expanding to **7 normalized tables in 3NF/BCNF** (`organizations`, `role_categories`, `locations`, `data_sources`, `internships`, `skills`, `internship_skills`) eliminates all update/insertion/deletion anomalies while keeping the schema lean and strictly aligned with the SRS.
