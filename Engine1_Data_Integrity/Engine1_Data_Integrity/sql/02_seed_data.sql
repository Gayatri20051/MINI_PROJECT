-- ============================================================================
-- Engine 1: Data & Integrity — Realistic Sample Dataset (Seed Data)
-- Project : Internship Openings Search and Ranking System
-- Purpose : Populates lookup tables and 16 fictional sample/demo internship
--           records (not verified live openings), including intentional missing
--           optional fields, unpaid/paid/unknown stipends, expired records,
--           and a cross-source near-duplicate pair for testing FRs & edge cases.
-- ============================================================================

USE internship_search_db;

-- Clear existing data in safe FK order
DELETE FROM internship_skills;
DELETE FROM internships;
DELETE FROM skills;
DELETE FROM data_sources;
DELETE FROM locations;
DELETE FROM role_categories;
DELETE FROM organizations;

ALTER TABLE organizations AUTO_INCREMENT = 1;
ALTER TABLE role_categories AUTO_INCREMENT = 1;
ALTER TABLE locations AUTO_INCREMENT = 1;
ALTER TABLE data_sources AUTO_INCREMENT = 1;
ALTER TABLE skills AUTO_INCREMENT = 1;
ALTER TABLE internships AUTO_INCREMENT = 1;

-- ----------------------------------------------------------------------------
-- 1. Organizations
-- ----------------------------------------------------------------------------
INSERT INTO organizations (organization_name, website_url) VALUES
('Infosys', 'https://www.infosys.com/careers'),
('Tata Consultancy Services', 'https://www.tcs.com/careers'),
('Zoho Corporation', 'https://www.zoho.com/careers'),
('Razorpay', 'https://razorpay.com/jobs'),
('Flipkart', 'https://www.flipkartcareers.com'),
('Freshworks', 'https://www.freshworks.com/company/careers'),
('Persistent Systems', 'https://www.persistent.com/careers'),
('Postman', 'https://www.postman.com/company/careers'),
('KLE Tech Innovation Hub', 'https://www.kletech.ac.in'),
('Swiggy', 'https://careers.swiggy.com'),
('CloudNova Labs', NULL);

-- ----------------------------------------------------------------------------
-- 2. Role Categories
-- ----------------------------------------------------------------------------
INSERT INTO role_categories (category_name, description) VALUES
('Software Development', 'General backend, full-stack, and application engineering internships'),
('Web Development', 'Frontend, backend, and responsive web application development'),
('Data Science & Analytics', 'Data analysis, SQL reporting, business intelligence, and visualization'),
('AI / Machine Learning', 'Machine learning modeling, NLP, and applied AI engineering'),
('UI/UX Design', 'User interface design, wireframing, prototyping, and usability testing'),
('Cybersecurity', 'Application security, vulnerability assessment, and network defense'),
('Cloud & DevOps', 'Cloud infrastructure, CI/CD pipelines, containerization, and automation'),
('Mobile App Development', 'Android, iOS, and cross-platform mobile engineering');

-- ----------------------------------------------------------------------------
-- 3. Locations
-- ----------------------------------------------------------------------------
INSERT INTO locations (city, state, country) VALUES
('Bengaluru', 'Karnataka', 'India'),
('Hubballi', 'Karnataka', 'India'),
('Hyderabad', 'Telangana', 'India'),
('Pune', 'Maharashtra', 'India'),
('Chennai', 'Tamil Nadu', 'India'),
('Mumbai', 'Maharashtra', 'India'),
('Noida', 'Uttar Pradesh', 'India');

-- ----------------------------------------------------------------------------
-- 4. Data Sources
-- ----------------------------------------------------------------------------
INSERT INTO data_sources (source_name, source_type, base_url, is_permitted) VALUES
('Company Career Portal', 'Company Portal', 'https://careers.example.org', TRUE),
('University Placement Cell', 'University Placement', 'https://placements.kletech.ac.in', TRUE),
('National Internship Portal', 'Job Board', 'https://internships.example.gov.in', TRUE),
('Curated Campus Dataset', 'Curated Dataset', NULL, TRUE),
('Restricted External Scraper', 'Job Board', 'https://blocked-source.example.com', FALSE);

-- ----------------------------------------------------------------------------
-- 5. Skills
-- ----------------------------------------------------------------------------
INSERT INTO skills (skill_name) VALUES
('Python'),
('Java'),
('JavaScript'),
('TypeScript'),
('SQL'),
('MySQL'),
('React'),
('Node.js'),
('Express.js'),
('HTML'),
('CSS'),
('C'),
('Git'),
('Docker'),
('Machine Learning'),
('Data Analysis'),
('Power BI'),
('Figma'),
('Linux'),
('REST APIs'),
('Flutter'),
('Cybersecurity'),
('AWS');

-- ----------------------------------------------------------------------------
-- 6. Internships (16 realistic records covering complete + edge cases)
-- ----------------------------------------------------------------------------
INSERT INTO internships (
    organization_id, category_id, location_id, source_id, external_listing_id,
    role_title, description, work_mode, duration_weeks,
    stipend_amount, stipend_currency, deadline, application_url,
    posted_at, updated_at, record_status
) VALUES
-- 1. Complete backend listing in Bengaluru (Hybrid, 12 weeks, paid)
(4, 1, 1, 1, 'RZP-2026-101',
 'Backend Engineering Intern',
 'Build scalable payment microservice APIs using Node.js, MySQL, and REST APIs with automated test coverage.',
 'Hybrid', 12, 30000.00, 'INR', '2027-01-15', 'https://razorpay.com/jobs/backend-intern-2026',
 '2026-11-25 10:00:00', '2026-11-28 14:30:00', 'Active'),

-- 2. Complete web dev listing in Chennai (On-site, 24 weeks, paid)
(3, 2, 5, 1, 'ZOHO-WEB-09',
 'Web Application Developer Intern',
 'Develop responsive web modules using HTML, CSS, JavaScript, React, and MySQL databases.',
 'On-site', 24, 20000.00, 'INR', '2027-01-20', 'https://www.zoho.com/careers/web-intern',
 '2026-11-28 09:15:00', '2026-11-30 11:00:00', 'Active'),

-- 3. Data Analyst listing in Hubballi (On-site, 8 weeks, paid)
(9, 3, 2, 2, 'KLE-TPO-44',
 'Junior Data Analyst Intern',
 'Analyze academic and operational datasets using SQL, MySQL, Python, and Power BI dashboards.',
 'On-site', 8, 8000.00, 'INR', '2026-12-28', 'https://www.kletech.ac.in/placements/data-analyst-intern',
 '2026-11-20 11:30:00', '2026-11-29 16:00:00', 'Active'),

-- 4. Remote Python / ML listing with NO specific location (location_id = NULL)
(5, 4, NULL, 1, 'FK-ML-302',
 'Machine Learning Research Intern',
 'Work on product search ranking features using Python, Machine Learning, and SQL feature pipelines.',
 'Remote', 16, 35000.00, 'INR', '2027-01-10', 'https://www.flipkartcareers.com/ml-intern-2026',
 '2026-11-29 15:00:00', '2026-12-01 09:45:00', 'Active'),

-- 5. Unpaid local internship (stipend_amount = 0.00) with NO application URL (offline placement)
(9, 2, 2, 2, 'KLE-TPO-45',
 'Campus Portal Frontend Intern',
 'Assist the university web cell in maintaining accessible student information pages using HTML, CSS, and JavaScript.',
 'On-site', 6, 0.00, 'INR', '2026-12-22', NULL,
 '2026-11-22 10:15:00', '2026-11-22 10:15:00', 'Active'),

-- 6. Undisclosed stipend (NULL) & rolling deadline (deadline = NULL)
(8, 1, 1, 1, 'PM-API-88',
 'API Platform Engineering Intern',
 'Design, document, and test REST APIs and developer workflows using Node.js, JavaScript, and Git.',
 'Remote', 12, NULL, NULL, NULL, 'https://www.postman.com/company/careers/api-intern',
 '2026-11-27 12:00:00', '2026-12-01 12:00:00', 'Active'),

-- 7. Missing work_mode (NULL) and missing duration_weeks (NULL)
(1, 1, 1, 3, 'NIP-INF-710',
 'Software Engineering Intern',
 'Collaborate with enterprise Java and SQL teams on backend application modules.',
 NULL, NULL, 15000.00, 'INR', '2027-01-05', 'https://www.infosys.com/careers/internships/se-2026',
 '2026-11-18 08:30:00', '2026-11-25 10:00:00', 'Active'),

-- 8. Cross-source near-duplicate of #7 (different source, NULL deadline, On-site work_mode)
(1, 1, 1, 4, 'CUR-INF-12',
 'Software Engineering Intern',
 'Enterprise Java and MySQL internship opportunity in Bengaluru campus.',
 'On-site', 12, 15000.00, 'INR', NULL, 'https://www.infosys.com/careers/internships/se-2026',
 '2026-11-19 09:00:00', '2026-11-26 10:00:00', 'Active'),

-- 9. Cybersecurity Intern in Pune (Hybrid, 12 weeks)
(7, 6, 4, 1, 'PERS-SEC-14',
 'Cybersecurity Analyst Intern',
 'Perform vulnerability scanning, Linux hardening, and security log analysis.',
 'Hybrid', 12, 18000.00, 'INR', '2027-01-12', 'https://www.persistent.com/careers/cybersec-intern',
 '2026-11-26 14:20:00', '2026-11-30 17:10:00', 'Active'),

-- 10. Cloud & DevOps Intern in Hyderabad (On-site, 24 weeks)
(2, 7, 3, 3, 'NIP-TCS-505',
 'Cloud & DevOps Intern',
 'Support container deployments using Docker, Linux, AWS, and Git CI/CD pipelines.',
 'On-site', 24, 12000.00, 'INR', '2027-02-01', 'https://www.tcs.com/careers/cloud-devops-intern',
 '2026-11-30 10:00:00', '2026-12-01 18:00:00', 'Active'),

-- 11. UI/UX Design Intern (Remote, 8 weeks)
(6, 5, 5, 1, 'FW-UX-202',
 'UI/UX Design Intern',
 'Create user flows, wireframes, and interactive prototypes in Figma with HTML/CSS handoff.',
 'Remote', 8, 22000.00, 'INR', '2027-01-08', 'https://www.freshworks.com/company/careers/ux-intern',
 '2026-11-24 13:00:00', '2026-11-29 13:00:00', 'Active'),

-- 12. Mobile App Development Intern in Bengaluru (Hybrid, 12 weeks)
(10, 8, 1, 1, 'SWG-MOB-77',
 'Mobile App Development Intern',
 'Build cross-platform consumer features with Flutter, REST APIs, and Git.',
 'Hybrid', 12, 25000.00, 'INR', '2026-12-30', 'https://careers.swiggy.com/mobile-intern',
 '2026-12-01 09:00:00', '2026-12-02 09:00:00', 'Active'),

-- 13. Uncategorized & minimal listing (category_id = NULL, description = NULL) for missing-data testing
(11, NULL, 4, 4, NULL,
 'Systems Programming Intern',
 NULL,
 'Remote', 6, 10000.00, 'INR', '2027-01-25', NULL,
 '2026-12-01 11:00:00', '2026-12-01 11:00:00', 'Active'),

-- 14. Full Stack React + Node Intern in Noida (Hybrid, 16 weeks)
(6, 2, 7, 3, 'NIP-FW-889',
 'Full Stack Web Intern',
 'Build customer dashboard features using React, TypeScript, Node.js, Express.js, and MySQL.',
 'Hybrid', 16, 24000.00, 'INR', '2027-01-18', 'https://www.freshworks.com/company/careers/fullstack-intern',
 '2026-11-28 16:45:00', '2026-12-01 10:15:00', 'Active'),

-- 15. Expired internship (deadline already passed relative to 2026-12-02)
(2, 1, 6, 3, 'NIP-TCS-101',
 'Java Backend Intern',
 'Archived autumn cohort internship for Java and SQL development.',
 'On-site', 8, 10000.00, 'INR', '2026-11-15', 'https://www.tcs.com/careers/java-intern-oct',
 '2026-10-15 09:00:00', '2026-11-16 00:00:00', 'Expired'),

-- 16. Record from unpermitted source (should be hidden from views/public search)
(11, 3, 1, 5, 'BLK-999',
 'Unauthorized Scraped Data Intern',
 'Sample row from a non-permitted source used to verify source permission filtering.',
 'Remote', 8, 12000.00, 'INR', '2027-01-30', 'https://blocked-source.example.com/job/999',
 '2026-12-01 08:00:00', '2026-12-01 08:00:00', 'Active');

-- ----------------------------------------------------------------------------
-- 7. Internship-Skill Mappings
-- ----------------------------------------------------------------------------
-- 1: Backend Engineering Intern (Razorpay) -> Node.js, MySQL, REST APIs, Git (required), Docker (preferred)
INSERT INTO internship_skills (internship_id, skill_id, is_required) VALUES
(1, 8, TRUE),
(1, 6, TRUE),
(1, 20, TRUE),
(1, 13, TRUE),
(1, 14, FALSE),

-- 2: Web Application Developer Intern (Zoho) -> HTML, CSS, JavaScript, React, MySQL
(2, 10, TRUE),
(2, 11, TRUE),
(2, 3, TRUE),
(2, 7, TRUE),
(2, 6, TRUE),

-- 3: Junior Data Analyst Intern (KLE) -> SQL, MySQL, Python, Data Analysis, Power BI (preferred)
(3, 5, TRUE),
(3, 6, TRUE),
(3, 1, TRUE),
(3, 16, TRUE),
(3, 17, FALSE),

-- 4: Machine Learning Research Intern (Flipkart) -> Python, Machine Learning, SQL
(4, 1, TRUE),
(4, 15, TRUE),
(4, 5, TRUE),

-- 5: Campus Portal Frontend Intern (KLE) -> HTML, CSS, JavaScript
(5, 10, TRUE),
(5, 11, TRUE),
(5, 3, TRUE),

-- 6: API Platform Engineering Intern (Postman) -> JavaScript, Node.js, REST APIs, Git
(6, 3, TRUE),
(6, 8, TRUE),
(6, 20, TRUE),
(6, 13, TRUE),

-- 7: Software Engineering Intern (Infosys - NIP) -> Java, SQL, Git
(7, 2, TRUE),
(7, 5, TRUE),
(7, 13, FALSE),

-- 8: Software Engineering Intern (Infosys - Curated) -> Java, MySQL
(8, 2, TRUE),
(8, 6, TRUE),

-- 9: Cybersecurity Analyst Intern (Persistent) -> Cybersecurity, Linux, Python
(9, 22, TRUE),
(9, 19, TRUE),
(9, 1, FALSE),

-- 10: Cloud & DevOps Intern (TCS) -> Docker, Linux, AWS, Git
(10, 14, TRUE),
(10, 19, TRUE),
(10, 23, TRUE),
(10, 13, TRUE),

-- 11: UI/UX Design Intern (Freshworks) -> Figma, HTML, CSS
(11, 18, TRUE),
(11, 10, FALSE),
(11, 11, FALSE),

-- 12: Mobile App Development Intern (Swiggy) -> Flutter, REST APIs, Git
(12, 21, TRUE),
(12, 20, TRUE),
(12, 13, TRUE),

-- 13: Systems Programming Intern (CloudNova) -> C, Linux
(13, 12, TRUE),
(13, 19, TRUE),

-- 14: Full Stack Web Intern (Freshworks) -> React, TypeScript, Node.js, Express.js, MySQL
(14, 7, TRUE),
(14, 4, TRUE),
(14, 8, TRUE),
(14, 9, TRUE),
(14, 6, TRUE),

-- 15: Java Backend Intern (Expired) -> Java, SQL
(15, 2, TRUE),
(15, 5, TRUE);
