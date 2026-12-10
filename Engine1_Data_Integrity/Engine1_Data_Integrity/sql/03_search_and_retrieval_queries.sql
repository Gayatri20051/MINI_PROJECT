-- ============================================================================
-- Engine 1: Data & Integrity — Search, Filter & Retrieval SQL Queries
-- Project : Internship Openings Search and Ranking System
-- Purpose : Parameterized SQL query templates supporting FR-01..FR-04, FR-07,
--           FR-08, FR-09, FR-11, FR-13, and extracting all 6 SRS ranking input
--           fields without implementing the ranking algorithm.
-- Notes   : Session variables (@param) are initialized below with sample values
--           so the file can be executed directly for verification, or adapted
--           into prepared statements (?) by the Backend layer.
-- ============================================================================

USE internship_search_db;

-- ----------------------------------------------------------------------------
-- Query 1 (FR-02): Keyword Search
-- Searches role_title, organization_name, category_name, description, and skills.
-- Uses LIKE so short technical keywords ('C', 'AI', 'ML', 'SQL') match reliably.
-- ----------------------------------------------------------------------------
SET @kw = 'python';

SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.category_name,
    v.city,
    v.work_mode,
    v.duration_weeks,
    v.stipend_amount,
    v.stipend_currency,
    v.deadline,
    v.posted_at,
    v.skills_list
FROM vw_internship_listings v
WHERE v.record_status = 'Active'
  AND (
      v.role_title LIKE CONCAT('%', @kw, '%')
      OR v.organization_name LIKE CONCAT('%', @kw, '%')
      OR COALESCE(v.category_name, '') LIKE CONCAT('%', @kw, '%')
      OR COALESCE(v.description, '') LIKE CONCAT('%', @kw, '%')
      OR COALESCE(v.skills_list, '') LIKE CONCAT('%', @kw, '%')
  )
ORDER BY v.posted_at DESC, v.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 2 (FR-03): Filter by Role Title & Role Category
-- ----------------------------------------------------------------------------
SET @role_term = 'intern';
SET @category_name = 'Software Development';

SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.category_name,
    v.work_mode,
    v.duration_weeks,
    v.deadline
FROM vw_internship_listings v
WHERE v.record_status = 'Active'
  AND (@role_term IS NULL OR v.role_title LIKE CONCAT('%', @role_term, '%'))
  AND (@category_name IS NULL OR v.category_name = @category_name)
ORDER BY v.posted_at DESC, v.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 3 (FR-03): Filter by Organization Name
-- ----------------------------------------------------------------------------
SET @org_name = 'Infosys';

SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.city,
    v.work_mode,
    v.duration_weeks,
    v.source_name,
    v.deadline
FROM vw_internship_listings v
WHERE v.record_status = 'Active'
  AND v.organization_name LIKE CONCAT('%', @org_name, '%')
ORDER BY v.posted_at DESC, v.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 4 (FR-03): Filter by Location (City / State / Country)
-- Missing location (NULL) is NOT treated as a confirmed match.
-- ----------------------------------------------------------------------------
SET @city_filter = 'Bengaluru';
SET @country_filter = 'India';

SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.city,
    v.state,
    v.country,
    v.work_mode,
    v.duration_weeks
FROM vw_internship_listings v
WHERE v.record_status = 'Active'
  AND v.location_id IS NOT NULL
  AND (@city_filter IS NULL OR v.city = @city_filter)
  AND (@country_filter IS NULL OR v.country = @country_filter)
ORDER BY v.posted_at DESC, v.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 5 (FR-03): Filter by Work Mode ('Remote' | 'Hybrid' | 'On-site')
-- Missing work_mode (NULL) does NOT match an explicit work mode filter.
-- ----------------------------------------------------------------------------
SET @work_mode_filter = 'Remote';

SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.city,
    v.work_mode,
    v.duration_weeks,
    v.deadline
FROM vw_internship_listings v
WHERE v.record_status = 'Active'
  AND v.work_mode = @work_mode_filter
ORDER BY v.posted_at DESC, v.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 6 (FR-03): Filter by Duration Range (in weeks)
-- Example: 8 to 16 weeks (approx. 2 to 4 months). Missing duration is excluded.
-- ----------------------------------------------------------------------------
SET @min_weeks = 8;
SET @max_weeks = 16;

SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.duration_weeks,
    v.work_mode,
    v.deadline
FROM vw_internship_listings v
WHERE v.record_status = 'Active'
  AND v.duration_weeks IS NOT NULL
  AND v.duration_weeks BETWEEN @min_weeks AND @max_weeks
ORDER BY v.duration_weeks ASC, v.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 7A (FR-03): Filter by ANY Matching Skill (OR semantics)
-- Returns active internships requiring at least one of the requested skills.
-- ----------------------------------------------------------------------------
SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.skills_list,
    COUNT(DISTINCT s.skill_id) AS matched_skill_count
FROM vw_internship_listings v
INNER JOIN internship_skills isk
    ON isk.internship_id = v.internship_id
INNER JOIN skills s
    ON s.skill_id = isk.skill_id
WHERE v.record_status = 'Active'
  AND s.normalized_name IN ('python', 'mysql')
GROUP BY
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.skills_list
ORDER BY matched_skill_count DESC, v.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 7B (FR-03): Filter by ALL Requested Skills (AND semantics)
-- Returns active internships containing every skill in the requested set.
-- ----------------------------------------------------------------------------
SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.skills_list
FROM vw_internship_listings v
INNER JOIN internship_skills isk
    ON isk.internship_id = v.internship_id
INNER JOIN skills s
    ON s.skill_id = isk.skill_id
WHERE v.record_status = 'Active'
  AND s.normalized_name IN ('node.js', 'mysql')
GROUP BY
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.skills_list
HAVING COUNT(DISTINCT s.skill_id) = 2
ORDER BY v.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 8 (FR-04 + Ranking Inputs): Combined Multi-Criteria Search
-- Combines keyword + optional filters and returns ALL 6 SRS ranking inputs
-- cleanly for the downstream Ranking Engine (no scoring calculation in SQL).
-- ----------------------------------------------------------------------------
SET @q_keyword   = 'backend';
SET @q_category  = NULL;          -- e.g., 'Software Development' or NULL for any
SET @q_org       = NULL;          -- e.g., 'Razorpay' or NULL for any
SET @q_city      = 'Bengaluru';   -- e.g., 'Bengaluru' or NULL for any
SET @q_work_mode = NULL;          -- e.g., 'Hybrid' or NULL for any
SET @q_min_weeks = 8;             -- NULL if no lower bound
SET @q_max_weeks = 24;            -- NULL if no upper bound
SET @q_skill     = 'mysql';       -- NULL if no mandatory skill filter

SELECT
    r.internship_id,
    -- Ranking Input #1: Skills (40% in Ranking Engine)
    r.required_skills,
    r.preferred_skills,
    r.has_skills,
    -- Ranking Input #2: Role / Category (20% in Ranking Engine)
    r.role_title,
    r.category_name,
    r.has_category,
    -- Ranking Input #3: Location (15% in Ranking Engine)
    r.city,
    r.state,
    r.country,
    r.has_location,
    -- Ranking Input #4: Work mode (10% in Ranking Engine)
    r.work_mode,
    r.has_work_mode,
    -- Ranking Input #5: Duration (10% in Ranking Engine)
    r.duration_weeks,
    r.has_duration,
    -- Ranking Input #6: Freshness / Deadline (5% in Ranking Engine)
    r.posted_at,
    r.updated_at,
    r.deadline,
    r.has_deadline,
    -- Additional display metadata
    r.organization_name
FROM vw_internship_ranking_inputs r
INNER JOIN internships i
    ON i.internship_id = r.internship_id
WHERE (@q_keyword IS NULL OR (
          r.role_title LIKE CONCAT('%', @q_keyword, '%')
          OR r.organization_name LIKE CONCAT('%', @q_keyword, '%')
          OR COALESCE(r.category_name, '') LIKE CONCAT('%', @q_keyword, '%')
          OR COALESCE(i.description, '') LIKE CONCAT('%', @q_keyword, '%')
          OR COALESCE(r.required_skills, '') LIKE CONCAT('%', @q_keyword, '%')
      ))
  AND (@q_category IS NULL OR r.category_name = @q_category)
  AND (@q_org IS NULL OR r.organization_name LIKE CONCAT('%', @q_org, '%'))
  AND (@q_city IS NULL OR r.city = @q_city)
  AND (@q_work_mode IS NULL OR r.work_mode = @q_work_mode)
  AND (@q_min_weeks IS NULL OR (r.duration_weeks IS NOT NULL AND r.duration_weeks >= @q_min_weeks))
  AND (@q_max_weeks IS NULL OR (r.duration_weeks IS NOT NULL AND r.duration_weeks <= @q_max_weeks))
  AND (@q_skill IS NULL OR EXISTS (
          SELECT 1
          FROM internship_skills isk
          INNER JOIN skills s ON s.skill_id = isk.skill_id
          WHERE isk.internship_id = r.internship_id
            AND s.normalized_name = LOWER(TRIM(@q_skill))
      ))
ORDER BY
    (r.deadline IS NULL) ASC,
    r.deadline ASC,
    r.updated_at DESC,
    r.internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 9 (FR-07 & FR-08): View Single Internship Details & Application URL
-- ----------------------------------------------------------------------------
SET @detail_id = 1;

SELECT
    v.internship_id,
    v.role_title,
    v.organization_name,
    v.organization_website,
    v.category_name,
    v.city,
    v.state,
    v.country,
    v.work_mode,
    v.duration_weeks,
    v.stipend_amount,
    v.stipend_currency,
    v.deadline,
    v.description,
    v.application_url,
    v.skills_list,
    v.source_name,
    v.posted_at,
    v.updated_at,
    v.record_status
FROM vw_internship_listings v
WHERE v.internship_id = @detail_id;

-- ----------------------------------------------------------------------------
-- Query 10 (FR-11): Deterministic Non-Ranking Sort Options
-- 10A: Newest listings first
-- 10B: Nearest upcoming deadline first (rolling/NULL deadlines placed last)
-- ----------------------------------------------------------------------------
SELECT
    internship_id,
    role_title,
    organization_name,
    posted_at,
    deadline
FROM vw_internship_listings
WHERE record_status = 'Active'
ORDER BY posted_at DESC, internship_id ASC;

SELECT
    internship_id,
    role_title,
    organization_name,
    deadline,
    updated_at
FROM vw_internship_listings
WHERE record_status = 'Active'
ORDER BY (deadline IS NULL) ASC, deadline ASC, updated_at DESC, internship_id ASC;

-- ----------------------------------------------------------------------------
-- Query 11 (FR-13): Cross-Source Near-Duplicate Detection Audit Query
-- Identifies active listings sharing the same organization and normalized
-- role title across different sources or differing optional attributes.
-- ----------------------------------------------------------------------------
SELECT
    o.organization_name,
    LOWER(TRIM(i1.role_title)) AS normalized_role_title,
    i1.internship_id AS primary_internship_id,
    ds1.source_name AS primary_source,
    i1.work_mode AS primary_work_mode,
    i1.deadline AS primary_deadline,
    i2.internship_id AS duplicate_candidate_id,
    ds2.source_name AS candidate_source,
    i2.work_mode AS candidate_work_mode,
    i2.deadline AS candidate_deadline
FROM internships i1
INNER JOIN internships i2
    ON i1.organization_id = i2.organization_id
   AND LOWER(TRIM(i1.role_title)) = LOWER(TRIM(i2.role_title))
   AND i1.internship_id < i2.internship_id
INNER JOIN organizations o
    ON o.organization_id = i1.organization_id
LEFT JOIN data_sources ds1
    ON ds1.source_id = i1.source_id
LEFT JOIN data_sources ds2
    ON ds2.source_id = i2.source_id
WHERE i1.record_status = 'Active'
  AND i2.record_status = 'Active';

-- ----------------------------------------------------------------------------
-- Query 12 (FR-09): Empty Result Set Handling Verification
-- Confirms impossible/non-matching filter combinations cleanly return 0 rows.
-- ----------------------------------------------------------------------------
SELECT
    v.internship_id,
    v.role_title,
    v.organization_name
FROM vw_internship_listings v
WHERE v.record_status = 'Active'
  AND v.city = 'NonExistentCityXYZ';
