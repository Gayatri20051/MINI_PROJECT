# Engine 1 – Data & Integrity (MySQL)

**Project:** Internship Openings Search and Ranking System (BCA V Semester Mini Project — Team 20)  
**Module:** Engine 1 – Data & Integrity  
**Database:** MySQL 8.0+ (`internship_search_db`, `InnoDB`, `utf8mb4`)

---

## Folder Structure

```text
Engine1_Data_Integrity/
├── README.md
├── docs/
│   ├── 01_srs_database_analysis.md          # SRS & project-document requirement analysis
│   ├── 02_er_diagram.md                     # Mermaid ER diagram source, cardinalities & 3NF/BCNF notes
│   ├── er_diagram.png                       # High-resolution visual ER diagram (3784x3786 PNG)
│   ├── er_diagram.pdf                       # Printable vector ER diagram (A3 PDF)
│   ├── 03_data_dictionary.md                # Full column-level data dictionary & indexes
│   ├── 04_data_integrity_and_edge_cases.md  # Missing values, deduplication & consistency rules
│   └── 05_sql_test_cases.md                 # Test matrix & expected outcomes
└── sql/
    ├── 01_create_database_and_tables.sql    # Database, 7 tables, constraints, triggers & 2 views
    ├── 02_seed_data.sql                     # 16 realistic internship records & lookup tables
    ├── 03_search_and_retrieval_queries.sql  # Search, filter, detail, sort & dedup SQL queries
    └── 04_test_cases.sql                    # Executable verification & negative test suite
```

---

## Scope & Design Highlights

- **Normalized 7-Table Schema (3NF/BCNF):** `organizations`, `role_categories`, `locations`, `data_sources`, `skills`, `internships`, and `internship_skills`.
- **No Out-of-Scope Tables:** Excludes login, student profiles, and application tracking per the SRS core scope.
- **All 6 SRS Ranking Input Fields Supported (Without Scoring Logic):**
  1. **Skill match (40%)** → `skills` + `internship_skills`
  2. **Role/category match (20%)** → `internships.role_title` + `role_categories`
  3. **Location match (15%)** → `locations` (`city`, `state`, `country`)
  4. **Work mode match (10%)** → `internships.work_mode` (`Remote`, `Hybrid`, `On-site`)
  5. **Duration match (10%)** → `internships.duration_weeks`
  6. **Freshness/deadline (5%)** → `internships.posted_at`, `internships.updated_at`, `internships.deadline`
- **Integrity & Deduplication:** Stored generated lookup canonical keys, trigger-computed `SHA-256` `dedup_hash` (`UNIQUE`), `CHECK` constraints, `FOREIGN KEY` constraints, and normalization triggers.
- **Permitted-Source Governance:** Both `vw_internship_listings` and `vw_internship_ranking_inputs` enforce `INNER JOIN data_sources ... WHERE ds.is_permitted = TRUE`, excluding unpermitted sources (`is_permitted = FALSE`) as well as records with `source_id IS NULL`.

> **Sample Data Notice:** All companies, internship listings, stipends, deadlines, and application URLs in `sql/02_seed_data.sql` are **fictional sample/demo data** created strictly for schema validation and testing—they are **not verified live internship openings**.

---

## Setup & Execution Instructions

### Prerequisites
- **MySQL Server 8.0+** (required for functional `CHECK` constraints, `REGEXP_REPLACE`, and `utf8mb4_0900_ai_ci` collation)
- MySQL CLI client (`mysql`) or MySQL Workbench

### Step 1: Create Database, Tables, Triggers, and Views
```bash
mysql -u root -p < sql/01_create_database_and_tables.sql
```
*(In PowerShell on Windows:)*
```powershell
Get-Content sql/01_create_database_and_tables.sql -Raw | mysql -u root -p
```

### Step 2: Load Sample Internship Data
```bash
mysql -u root -p < sql/02_seed_data.sql
```
*(PowerShell:)*
```powershell
Get-Content sql/02_seed_data.sql -Raw | mysql -u root -p
```

### Step 3: Run Search & Retrieval Queries
```bash
mysql -u root -p < sql/03_search_and_retrieval_queries.sql
```
*(PowerShell:)*
```powershell
Get-Content sql/03_search_and_retrieval_queries.sql -Raw | mysql -u root -p
```

### Step 4: Execute the Automated SQL Test Suite
```bash
mysql -u root -p < sql/04_test_cases.sql
```
*(PowerShell:)*
```powershell
Get-Content sql/04_test_cases.sql -Raw | mysql -u root -p
```

### Verification Checklist
- Verify `7` base tables and `2` views (`vw_internship_listings`, `vw_internship_ranking_inputs`) exist inside `internship_search_db`.
- Confirm `sql/04_test_cases.sql` reports `19` total tests with `19` `PASS` and `0` `FAIL`.
