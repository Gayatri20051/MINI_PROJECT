-- ============================================================================
-- Engine 1: Data & Integrity — Database & Schema Creation Script
-- Project : Internship Openings Search and Ranking System (BCA Mini Project)
-- RDBMS   : MySQL 8.0+ (InnoDB, utf8mb4)
-- Scope   : Normalized internship storage, integrity constraints, 6 ranking
--           input fields, and retrieval views (NO ranking algorithm logic).
-- ============================================================================

CREATE DATABASE IF NOT EXISTS internship_search_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

USE internship_search_db;

-- Drop dependent views and tables in reverse dependency order for clean re-runs
DROP VIEW IF EXISTS vw_internship_ranking_inputs;
DROP VIEW IF EXISTS vw_internship_listings;

DROP TABLE IF EXISTS internship_skills;
DROP TABLE IF EXISTS internships;
DROP TABLE IF EXISTS skills;
DROP TABLE IF EXISTS data_sources;
DROP TABLE IF EXISTS locations;
DROP TABLE IF EXISTS role_categories;
DROP TABLE IF EXISTS organizations;

-- ----------------------------------------------------------------------------
-- 1. organizations
-- ----------------------------------------------------------------------------
CREATE TABLE organizations (
    organization_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_name VARCHAR(150) NOT NULL,
    normalized_name   VARCHAR(150) GENERATED ALWAYS AS (LOWER(TRIM(organization_name))) STORED NOT NULL,
    website_url       VARCHAR(500) NULL DEFAULT NULL,
    created_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (organization_id),
    UNIQUE KEY uq_organizations_normalized_name (normalized_name),
    FULLTEXT KEY ftx_organizations_name (organization_name),
    CONSTRAINT chk_organizations_name_not_blank
        CHECK (CHAR_LENGTH(TRIM(organization_name)) > 0),
    CONSTRAINT chk_organizations_website_url
        CHECK (website_url IS NULL OR website_url REGEXP '^https?://.+')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- ----------------------------------------------------------------------------
-- 2. role_categories (Supports Ranking Factor #2: Role/category match - 20%)
-- ----------------------------------------------------------------------------
CREATE TABLE role_categories (
    category_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
    category_name   VARCHAR(100) NOT NULL,
    normalized_name VARCHAR(100) GENERATED ALWAYS AS (LOWER(TRIM(category_name))) STORED NOT NULL,
    description     VARCHAR(255) NULL DEFAULT NULL,
    created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (category_id),
    UNIQUE KEY uq_role_categories_normalized_name (normalized_name),
    CONSTRAINT chk_role_categories_name_not_blank
        CHECK (CHAR_LENGTH(TRIM(category_name)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- ----------------------------------------------------------------------------
-- 3. locations (Supports Ranking Factor #3: Location match - 15%)
-- ----------------------------------------------------------------------------
CREATE TABLE locations (
    location_id    INT UNSIGNED NOT NULL AUTO_INCREMENT,
    city           VARCHAR(100) NOT NULL,
    state          VARCHAR(100) NULL DEFAULT NULL,
    country        VARCHAR(100) NOT NULL DEFAULT 'India',
    normalized_key VARCHAR(310) GENERATED ALWAYS AS (
        CONCAT(
            LOWER(TRIM(city)), '|',
            LOWER(TRIM(COALESCE(state, ''))), '|',
            LOWER(TRIM(country))
        )
    ) STORED NOT NULL,
    created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (location_id),
    UNIQUE KEY uq_locations_normalized_key (normalized_key),
    KEY idx_locations_city_country (city, country),
    CONSTRAINT chk_locations_city_not_blank
        CHECK (CHAR_LENGTH(TRIM(city)) > 0),
    CONSTRAINT chk_locations_country_not_blank
        CHECK (CHAR_LENGTH(TRIM(country)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- ----------------------------------------------------------------------------
-- 4. data_sources (Models SRS Configured Data Source / DFD External Provider)
-- ----------------------------------------------------------------------------
CREATE TABLE data_sources (
    source_id       INT UNSIGNED NOT NULL AUTO_INCREMENT,
    source_name     VARCHAR(120) NOT NULL,
    normalized_name VARCHAR(120) GENERATED ALWAYS AS (LOWER(TRIM(source_name))) STORED NOT NULL,
    source_type     ENUM(
                        'Company Portal',
                        'Job Board',
                        'University Placement',
                        'Curated Dataset',
                        'Social Platform',
                        'Other'
                    ) NOT NULL DEFAULT 'Other',
    base_url        VARCHAR(500) NULL DEFAULT NULL,
    is_permitted    BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (source_id),
    UNIQUE KEY uq_data_sources_normalized_name (normalized_name),
    CONSTRAINT chk_data_sources_name_not_blank
        CHECK (CHAR_LENGTH(TRIM(source_name)) > 0),
    CONSTRAINT chk_data_sources_base_url
        CHECK (base_url IS NULL OR base_url REGEXP '^https?://.+')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- ----------------------------------------------------------------------------
-- 5. skills (Supports Ranking Factor #1: Skill match - 40%)
-- ----------------------------------------------------------------------------
CREATE TABLE skills (
    skill_id        INT UNSIGNED NOT NULL AUTO_INCREMENT,
    skill_name      VARCHAR(80) NOT NULL,
    normalized_name VARCHAR(80) GENERATED ALWAYS AS (LOWER(TRIM(skill_name))) STORED NOT NULL,
    created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (skill_id),
    UNIQUE KEY uq_skills_normalized_name (normalized_name),
    CONSTRAINT chk_skills_name_not_blank
        CHECK (CHAR_LENGTH(TRIM(skill_name)) > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- ----------------------------------------------------------------------------
-- 6. internships (Core entity storing listings + remaining ranking inputs)
-- ----------------------------------------------------------------------------
CREATE TABLE internships (
    internship_id       INT UNSIGNED NOT NULL AUTO_INCREMENT,
    organization_id     INT UNSIGNED NOT NULL,
    category_id         INT UNSIGNED NULL DEFAULT NULL,
    location_id         INT UNSIGNED NULL DEFAULT NULL,
    source_id           INT UNSIGNED NULL DEFAULT NULL,
    external_listing_id VARCHAR(120) NULL DEFAULT NULL,
    role_title          VARCHAR(180) NOT NULL,
    description         TEXT NULL DEFAULT NULL,
    work_mode           ENUM('Remote', 'Hybrid', 'On-site') NULL DEFAULT NULL,
    duration_weeks      SMALLINT UNSIGNED NULL DEFAULT NULL,
    stipend_amount      DECIMAL(10, 2) NULL DEFAULT NULL,
    stipend_currency    CHAR(3) NULL DEFAULT NULL,
    deadline            DATE NULL DEFAULT NULL,
    application_url     VARCHAR(500) NULL DEFAULT NULL,
    posted_at           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    record_status       ENUM('Active', 'Expired', 'Inactive') NOT NULL DEFAULT 'Active',
    dedup_hash          CHAR(64) NOT NULL,
    PRIMARY KEY (internship_id),
    UNIQUE KEY uq_internships_dedup (dedup_hash),
    UNIQUE KEY uq_internships_source_external (source_id, external_listing_id),
    KEY idx_internships_status_deadline (record_status, deadline),
    KEY idx_internships_status_posted (record_status, posted_at),
    KEY idx_internships_work_mode (work_mode),
    KEY idx_internships_duration (duration_weeks),
    KEY idx_internships_organization (organization_id),
    KEY idx_internships_category (category_id),
    KEY idx_internships_location (location_id),
    FULLTEXT KEY ftx_internships_search (role_title, description),
    CONSTRAINT fk_internships_organization
        FOREIGN KEY (organization_id) REFERENCES organizations (organization_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_internships_category
        FOREIGN KEY (category_id) REFERENCES role_categories (category_id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_internships_location
        FOREIGN KEY (location_id) REFERENCES locations (location_id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_internships_source
        FOREIGN KEY (source_id) REFERENCES data_sources (source_id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT chk_internships_title_not_blank
        CHECK (CHAR_LENGTH(TRIM(role_title)) > 0),
    CONSTRAINT chk_internships_duration_range
        CHECK (duration_weeks IS NULL OR (duration_weeks BETWEEN 1 AND 104)),
    CONSTRAINT chk_internships_stipend_non_neg
        CHECK (stipend_amount IS NULL OR stipend_amount >= 0),
    CONSTRAINT chk_internships_stipend_currency
        CHECK (
            (stipend_amount IS NULL AND stipend_currency IS NULL)
            OR (stipend_amount IS NOT NULL AND stipend_currency REGEXP '^[A-Z]{3}$')
        ),
    CONSTRAINT chk_internships_application_url
        CHECK (application_url IS NULL OR application_url REGEXP '^https?://.+'),
    CONSTRAINT chk_internships_deadline_vs_posted
        CHECK (deadline IS NULL OR deadline >= DATE(posted_at))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- ----------------------------------------------------------------------------
-- 7. internship_skills (M:N bridge resolving internship <-> skill requirement)
-- ----------------------------------------------------------------------------
CREATE TABLE internship_skills (
    internship_id INT UNSIGNED NOT NULL,
    skill_id      INT UNSIGNED NOT NULL,
    is_required   BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (internship_id, skill_id),
    KEY idx_internship_skills_skill (skill_id, internship_id),
    CONSTRAINT fk_is_internship
        FOREIGN KEY (internship_id) REFERENCES internships (internship_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_is_skill
        FOREIGN KEY (skill_id) REFERENCES skills (skill_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- ----------------------------------------------------------------------------
-- Triggers: Input Normalization & Consistency Enforcement
-- ----------------------------------------------------------------------------
DELIMITER //

CREATE TRIGGER trg_internships_before_insert
BEFORE INSERT ON internships
FOR EACH ROW
BEGIN
    SET NEW.role_title = TRIM(REGEXP_REPLACE(NEW.role_title, '[[:space:]]+', ' '));

    IF NEW.description IS NOT NULL THEN
        SET NEW.description = NULLIF(TRIM(NEW.description), '');
    END IF;

    IF NEW.application_url IS NOT NULL THEN
        SET NEW.application_url = NULLIF(TRIM(NEW.application_url), '');
    END IF;

    IF NEW.external_listing_id IS NOT NULL THEN
        SET NEW.external_listing_id = NULLIF(TRIM(NEW.external_listing_id), '');
    END IF;

    IF NEW.stipend_amount IS NULL THEN
        SET NEW.stipend_currency = NULL;
    ELSE
        SET NEW.stipend_currency = UPPER(COALESCE(NULLIF(TRIM(NEW.stipend_currency), ''), 'INR'));
    END IF;

    SET NEW.dedup_hash = SHA2(
        CONCAT_WS(
            '|',
            NEW.organization_id,
            LOWER(TRIM(NEW.role_title)),
            COALESCE(NEW.location_id, 0),
            COALESCE(CAST(NEW.work_mode AS CHAR), 'UNSPECIFIED'),
            COALESCE(DATE_FORMAT(NEW.deadline, '%Y-%m-%d'), 'NO_DEADLINE')
        ),
        256
    );
END//

CREATE TRIGGER trg_internships_before_update
BEFORE UPDATE ON internships
FOR EACH ROW
BEGIN
    SET NEW.role_title = TRIM(REGEXP_REPLACE(NEW.role_title, '[[:space:]]+', ' '));

    IF NEW.description IS NOT NULL THEN
        SET NEW.description = NULLIF(TRIM(NEW.description), '');
    END IF;

    IF NEW.application_url IS NOT NULL THEN
        SET NEW.application_url = NULLIF(TRIM(NEW.application_url), '');
    END IF;

    IF NEW.external_listing_id IS NOT NULL THEN
        SET NEW.external_listing_id = NULLIF(TRIM(NEW.external_listing_id), '');
    END IF;

    IF NEW.stipend_amount IS NULL THEN
        SET NEW.stipend_currency = NULL;
    ELSE
        SET NEW.stipend_currency = UPPER(COALESCE(NULLIF(TRIM(NEW.stipend_currency), ''), 'INR'));
    END IF;

    SET NEW.dedup_hash = SHA2(
        CONCAT_WS(
            '|',
            NEW.organization_id,
            LOWER(TRIM(NEW.role_title)),
            COALESCE(NEW.location_id, 0),
            COALESCE(CAST(NEW.work_mode AS CHAR), 'UNSPECIFIED'),
            COALESCE(DATE_FORMAT(NEW.deadline, '%Y-%m-%d'), 'NO_DEADLINE')
        ),
        256
    );
END//

DELIMITER ;

-- ----------------------------------------------------------------------------
-- Views: Display & Ranking Input Extraction (No Scoring / Ranking Logic)
-- ----------------------------------------------------------------------------

-- View 1: Full normalized internship listings for display & detail retrieval
CREATE VIEW vw_internship_listings AS
SELECT
    i.internship_id,
    i.role_title,
    o.organization_id,
    o.organization_name,
    o.website_url AS organization_website,
    rc.category_id,
    rc.category_name,
    l.location_id,
    l.city,
    l.state,
    l.country,
    i.work_mode,
    i.duration_weeks,
    i.stipend_amount,
    i.stipend_currency,
    i.deadline,
    i.description,
    i.application_url,
    ds.source_id,
    ds.source_name,
    ds.source_type,
    i.external_listing_id,
    i.posted_at,
    i.updated_at,
    i.record_status,
    GROUP_CONCAT(DISTINCT s.skill_name ORDER BY s.skill_name SEPARATOR ', ') AS skills_list
FROM internships i
INNER JOIN organizations o
    ON o.organization_id = i.organization_id
LEFT JOIN role_categories rc
    ON rc.category_id = i.category_id
LEFT JOIN locations l
    ON l.location_id = i.location_id
INNER JOIN data_sources ds
    ON ds.source_id = i.source_id
LEFT JOIN internship_skills isk
    ON isk.internship_id = i.internship_id
LEFT JOIN skills s
    ON s.skill_id = isk.skill_id
WHERE ds.is_permitted = TRUE
GROUP BY
    i.internship_id,
    i.role_title,
    o.organization_id,
    o.organization_name,
    o.website_url,
    rc.category_id,
    rc.category_name,
    l.location_id,
    l.city,
    l.state,
    l.country,
    i.work_mode,
    i.duration_weeks,
    i.stipend_amount,
    i.stipend_currency,
    i.deadline,
    i.description,
    i.application_url,
    ds.source_id,
    ds.source_name,
    ds.source_type,
    i.external_listing_id,
    i.posted_at,
    i.updated_at,
    i.record_status;

-- View 2: Exposes all 6 SRS ranking input fields + NULL-awareness flags
-- (Strict separation: NO weights, NO scores, NO ranking algorithm)
CREATE VIEW vw_internship_ranking_inputs AS
SELECT
    i.internship_id,
    i.role_title,
    o.organization_name,
    rc.category_name,
    l.city,
    l.state,
    l.country,
    i.work_mode,
    i.duration_weeks,
    i.posted_at,
    i.updated_at,
    i.deadline,
    GROUP_CONCAT(DISTINCT CASE WHEN isk.is_required = TRUE THEN s.skill_name END ORDER BY s.skill_name SEPARATOR ', ') AS required_skills,
    GROUP_CONCAT(DISTINCT CASE WHEN isk.is_required = FALSE THEN s.skill_name END ORDER BY s.skill_name SEPARATOR ', ') AS preferred_skills,
    COUNT(DISTINCT isk.skill_id) AS skill_count,
    (COUNT(DISTINCT isk.skill_id) > 0) AS has_skills,
    (i.category_id IS NOT NULL) AS has_category,
    (i.location_id IS NOT NULL) AS has_location,
    (i.work_mode IS NOT NULL) AS has_work_mode,
    (i.duration_weeks IS NOT NULL) AS has_duration,
    (i.deadline IS NOT NULL) AS has_deadline
FROM internships i
INNER JOIN organizations o
    ON o.organization_id = i.organization_id
LEFT JOIN role_categories rc
    ON rc.category_id = i.category_id
LEFT JOIN locations l
    ON l.location_id = i.location_id
INNER JOIN data_sources ds
    ON ds.source_id = i.source_id
LEFT JOIN internship_skills isk
    ON isk.internship_id = i.internship_id
LEFT JOIN skills s
    ON s.skill_id = isk.skill_id
WHERE i.record_status = 'Active'
  AND ds.is_permitted = TRUE
GROUP BY
    i.internship_id,
    i.role_title,
    o.organization_name,
    rc.category_name,
    l.city,
    l.state,
    l.country,
    i.work_mode,
    i.duration_weeks,
    i.posted_at,
    i.updated_at,
    i.deadline;
