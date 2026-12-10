-- ============================================================================
-- Engine 1: Data & Integrity — Automated SQL Verification & Test Suite
-- Project : Internship Openings Search and Ranking System
-- Purpose : Executes positive retrieval tests, missing-data/edge-case tests,
--           and negative integrity tests (verifying invalid records & duplicates
--           are rejected by MySQL constraints and triggers).
-- Usage   : Run after 01_create_database_and_tables.sql and 02_seed_data.sql.
-- ============================================================================

USE internship_search_db;

DROP PROCEDURE IF EXISTS sp_run_engine1_tests;

DELIMITER //

CREATE PROCEDURE sp_run_engine1_tests()
BEGIN
    DECLARE v_err_caught BOOLEAN DEFAULT FALSE;
    DECLARE v_count INT DEFAULT 0;
    DECLARE v_str VARCHAR(500) DEFAULT NULL;
    DECLARE v_num DECIMAL(10, 2) DEFAULT NULL;
    DECLARE v_tmp_id INT UNSIGNED DEFAULT NULL;

    -- Temporary table to collect test results
    DROP TEMPORARY TABLE IF EXISTS tmp_test_results;
    CREATE TEMPORARY TABLE tmp_test_results (
        test_id VARCHAR(10) NOT NULL,
        category VARCHAR(40) NOT NULL,
        description VARCHAR(180) NOT NULL,
        expected VARCHAR(120) NOT NULL,
        actual VARCHAR(120) NOT NULL,
        status ENUM('PASS', 'FAIL') NOT NULL
    );

    -- ------------------------------------------------------------------------
    -- TC-01: Verify all 7 base tables exist and are populated
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_count
    FROM information_schema.tables
    WHERE table_schema = 'internship_search_db'
      AND table_type = 'BASE TABLE';

    INSERT INTO tmp_test_results VALUES (
        'TC-01', 'Schema', 'Verify 7 normalized base tables exist',
        '7 tables', CONCAT(v_count, ' tables'),
        IF(v_count = 7, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-02: Verify unpermitted and NULL-source records are excluded from views
    -- ------------------------------------------------------------------------
    INSERT INTO internships (organization_id, source_id, role_title, record_status)
    VALUES (11, NULL, 'Null Source Temp Intern', 'Active');
    SET v_tmp_id = LAST_INSERT_ID();

    SELECT
        (SELECT COUNT(*) FROM vw_internship_listings WHERE internship_id IN (16, v_tmp_id))
      + (SELECT COUNT(*) FROM vw_internship_ranking_inputs WHERE internship_id IN (16, v_tmp_id))
    INTO v_count;

    DELETE FROM internships WHERE internship_id = v_tmp_id;

    INSERT INTO tmp_test_results VALUES (
        'TC-02', 'Data Governance', 'Unpermitted (id=16) and NULL-source rows hidden from both views',
        '0 rows visible', CONCAT(v_count, ' rows visible'),
        IF(v_count = 0, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-03: Verify all 6 ranking inputs & NULL flags in vw_internship_ranking_inputs
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_count
    FROM vw_internship_ranking_inputs
    WHERE internship_id = 1
      AND has_skills = 1
      AND has_category = 1
      AND has_location = 1
      AND has_work_mode = 1
      AND has_duration = 1
      AND has_deadline = 1;

    INSERT INTO tmp_test_results VALUES (
        'TC-03', 'Ranking Inputs', 'Complete record (#1) reports all 6 ranking flags = 1',
        '1 row', CONCAT(v_count, ' row(s)'),
        IF(v_count = 1, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-04: Verify missing values are flagged accurately (record #13)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_count
    FROM vw_internship_ranking_inputs
    WHERE internship_id = 13
      AND has_category = 0
      AND category_name IS NULL
      AND has_skills = 1;

    INSERT INTO tmp_test_results VALUES (
        'TC-04', 'Missing Values', 'Uncategorized record (#13) sets has_category = 0 and NULL category',
        '1 row', CONCAT(v_count, ' row(s)'),
        IF(v_count = 1, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-05: Keyword search matches short skill term ('C')
    -- ------------------------------------------------------------------------
    SELECT COUNT(DISTINCT v.internship_id) INTO v_count
    FROM vw_internship_listings v
    INNER JOIN internship_skills isk ON isk.internship_id = v.internship_id
    INNER JOIN skills s ON s.skill_id = isk.skill_id
    WHERE v.record_status = 'Active'
      AND s.normalized_name = 'c';

    INSERT INTO tmp_test_results VALUES (
        'TC-05', 'Search (FR-02)', 'Short keyword/skill search for C matches Systems Programming Intern',
        '1 active match', CONCAT(v_count, ' active match(es)'),
        IF(v_count = 1, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-06: Combined filter (FR-04): Bengaluru + Hybrid + MySQL
    -- ------------------------------------------------------------------------
    SELECT COUNT(DISTINCT v.internship_id) INTO v_count
    FROM vw_internship_listings v
    INNER JOIN internship_skills isk ON isk.internship_id = v.internship_id
    INNER JOIN skills s ON s.skill_id = isk.skill_id
    WHERE v.record_status = 'Active'
      AND v.city = 'Bengaluru'
      AND v.work_mode = 'Hybrid'
      AND s.normalized_name = 'mysql';

    INSERT INTO tmp_test_results VALUES (
        'TC-06', 'Combined Filter', 'Bengaluru + Hybrid + MySQL matches Razorpay Backend Intern',
        '1 match', CONCAT(v_count, ' match(es)'),
        IF(v_count = 1, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-07: Empty result set handling (FR-09)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_count
    FROM vw_internship_listings
    WHERE record_status = 'Active'
      AND city = 'Atlantis';

    INSERT INTO tmp_test_results VALUES (
        'TC-07', 'Empty Results', 'Non-existent city returns 0 rows cleanly',
        '0 rows', CONCAT(v_count, ' rows'),
        IF(v_count = 0, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-08: Unpaid vs undisclosed stipend distinction
    -- ------------------------------------------------------------------------
    SELECT stipend_amount INTO v_num FROM internships WHERE internship_id = 5;
    SELECT COUNT(*) INTO v_count FROM internships WHERE internship_id = 6 AND stipend_amount IS NULL AND stipend_currency IS NULL;

    INSERT INTO tmp_test_results VALUES (
        'TC-08', 'Missing Values', 'Unpaid (0.00) distinguished from undisclosed (NULL)',
        '0.00 and NULL', CONCAT(COALESCE(CAST(v_num AS CHAR), 'NULL'), ' and count=', v_count),
        IF(v_num = 0.00 AND v_count = 1, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-09: Near-duplicate cross-source detection query (FR-13)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_count
    FROM internships i1
    INNER JOIN internships i2
        ON i1.organization_id = i2.organization_id
       AND LOWER(TRIM(i1.role_title)) = LOWER(TRIM(i2.role_title))
       AND i1.internship_id < i2.internship_id
    WHERE i1.record_status = 'Active' AND i2.record_status = 'Active';

    INSERT INTO tmp_test_results VALUES (
        'TC-09', 'Deduplication', 'Near-duplicate audit detects Infosys Software Engineering Intern pair',
        '1 pair', CONCAT(v_count, ' pair(s)'),
        IF(v_count = 1, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-10 (Negative): Reject blank role_title
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        INSERT INTO internships (organization_id, role_title) VALUES (1, '   ');
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-10', 'Validation', 'Blank whitespace role_title rejected by CHECK constraint',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Inserted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-11 (Negative): Reject out-of-range duration_weeks (0 and 200)
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        INSERT INTO internships (organization_id, role_title, duration_weeks) VALUES (1, 'Invalid Duration Test', 200);
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-11', 'Validation', 'duration_weeks = 200 rejected by chk_internships_duration_range',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Inserted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-12 (Negative): Reject negative stipend_amount
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        INSERT INTO internships (organization_id, role_title, stipend_amount) VALUES (1, 'Negative Stipend Test', -500.00);
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-12', 'Validation', 'Negative stipend_amount rejected by chk_internships_stipend_non_neg',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Inserted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-13 (Negative): Reject malformed application_url
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        INSERT INTO internships (organization_id, role_title, application_url) VALUES (1, 'Bad URL Test', 'ftp://invalid.example.com');
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-13', 'Validation', 'Non-HTTP application_url rejected by chk_internships_application_url',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Inserted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-14 (Negative): Reject deadline earlier than posted_at date
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        INSERT INTO internships (organization_id, role_title, posted_at, deadline)
        VALUES (1, 'Backdated Deadline Test', '2026-12-02 10:00:00', '2026-11-30');
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-14', 'Validation', 'deadline < DATE(posted_at) rejected by chk_internships_deadline_vs_posted',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Inserted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-15 (Negative): Reject duplicate skill differing only in case/spaces
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        INSERT INTO skills (skill_name) VALUES ('  python  ');
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-15', 'Deduplication', 'Case/space duplicate skill rejected by uq_skills_normalized_name',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Inserted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-16 (Negative): Reject exact duplicate internship via dedup_hash
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        INSERT INTO internships (
            organization_id, category_id, location_id, source_id,
            role_title, work_mode, duration_weeks, deadline
        ) VALUES (
            4, 1, 1, 2,
            '  backend   engineering   intern  ', 'Hybrid', 12, '2027-01-15'
        );
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-16', 'Deduplication', 'Whitespace/case duplicate internship rejected by uq_internships_dedup',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Inserted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-17 (Negative): Reject duplicate (source_id, external_listing_id)
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        INSERT INTO internships (
            organization_id, source_id, external_listing_id, role_title
        ) VALUES (
            4, 1, 'RZP-2026-101', 'Different Title Same External ID'
        );
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-17', 'Deduplication', 'Re-imported (source_id, external_listing_id) rejected by UNIQUE key',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Inserted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-18 (Negative): Reject deleting an organization referenced by internships
    -- ------------------------------------------------------------------------
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET v_err_caught = TRUE;
        SET v_err_caught = FALSE;
        DELETE FROM organizations WHERE organization_id = 4;
    END;
    INSERT INTO tmp_test_results VALUES (
        'TC-18', 'Referential Integrity', 'Deleting Razorpay blocked by ON DELETE RESTRICT FK',
        'Rejected (SQLEXCEPTION)', IF(v_err_caught, 'Rejected (SQLEXCEPTION)', 'Deleted unexpectedly'),
        IF(v_err_caught, 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- TC-19 (Trigger): Verify trigger normalizes title, blank URL, and currency
    -- ------------------------------------------------------------------------
    INSERT INTO internships (
        organization_id, role_title, application_url, stipend_amount, stipend_currency
    ) VALUES (
        11, '  Temp   QA   Intern  ', '   ', 11000.00, NULL
    );
    SET v_tmp_id = LAST_INSERT_ID();

    SELECT role_title, application_url, stipend_currency
      INTO v_str, @tmp_url, @tmp_curr
    FROM internships
    WHERE internship_id = v_tmp_id;

    DELETE FROM internships WHERE internship_id = v_tmp_id;

    INSERT INTO tmp_test_results VALUES (
        'TC-19', 'Trigger Normalization', 'Collapses spaces, blanks->NULL, defaults currency to INR',
        'Temp QA Intern | NULL | INR',
        CONCAT(v_str, ' | ', COALESCE(@tmp_url, 'NULL'), ' | ', COALESCE(@tmp_curr, 'NULL')),
        IF(v_str = 'Temp QA Intern' AND @tmp_url IS NULL AND @tmp_curr = 'INR', 'PASS', 'FAIL')
    );

    -- ------------------------------------------------------------------------
    -- Display full test report and summary
    -- ------------------------------------------------------------------------
    SELECT * FROM tmp_test_results ORDER BY test_id;

    SELECT
        COUNT(*) AS total_tests,
        SUM(status = 'PASS') AS passed,
        SUM(status = 'FAIL') AS failed
    FROM tmp_test_results;

    DROP TEMPORARY TABLE IF EXISTS tmp_test_results;
END//

DELIMITER ;

CALL sp_run_engine1_tests();
DROP PROCEDURE IF EXISTS sp_run_engine1_tests;
