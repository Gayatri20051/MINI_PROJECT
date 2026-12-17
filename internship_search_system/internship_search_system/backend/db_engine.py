"""
Engine 1 Database Adapter for the Internship Openings Search and Ranking System.

Supports:
1. MySQL 8.0+ (`internship_search_db`) when `DB_BACKEND=mysql` (or `MYSQL_HOST` /
   `MYSQL_PASSWORD` is configured and a MySQL driver is installed).
2. Automatic SQLite initialization (`backend/internship_search.db`) faithfully
   implementing Engine 1's 7 normalized tables, 2 views (`vw_internship_listings`,
   `vw_internship_ranking_inputs`), deduplication hash, and seed records loaded
   directly from `Engine1_Data_Integrity/Engine1_Data_Integrity/sql/02_seed_data.sql`,
   plus Engine 3's application/user/profile persistence tables.
"""

from __future__ import annotations

import hashlib
import os
import re
import sqlite3
from datetime import date, datetime, timedelta
from pathlib import Path
from typing import Any

from werkzeug.security import check_password_hash, generate_password_hash

BACKEND_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = BACKEND_DIR.parent.parent.parent
ENGINE1_SQL_DIR = (
    PROJECT_ROOT
    / "Engine1_Data_Integrity"
    / "Engine1_Data_Integrity"
    / "sql"
)
SEED_SQL_PATH = ENGINE1_SQL_DIR / "02_seed_data.sql"
SQLITE_DB_PATH = BACKEND_DIR / "internship_search.db"


def _compute_dedup_hash(
    organization_id: int,
    role_title: str,
    location_id: int | None,
    work_mode: str | None,
    deadline: str | None,
) -> str:
    """Mirror Engine 1's SHA-256 deduplication trigger formula."""
    normalized_title = re.sub(r"\s+", " ", (role_title or "").strip()).lower()
    raw = "|".join([
        str(organization_id),
        normalized_title,
        str(location_id if location_id is not None else 0),
        str(work_mode if work_mode else "UNSPECIFIED"),
        str(deadline if deadline else "NO_DEADLINE"),
    ])
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def _split_sql_statements(sql_text: str) -> list[str]:
    """Split SQL text into statements while respecting single-quoted strings and comments."""
    statements: list[str] = []
    buf: list[str] = []
    in_quote = False
    i = 0
    n = len(sql_text)

    while i < n:
        ch = sql_text[i]
        if not in_quote and ch == "-" and i + 1 < n and sql_text[i + 1] == "-":
            newline = sql_text.find("\n", i)
            if newline == -1:
                break
            i = newline + 1
            continue
        if ch == "'":
            if in_quote and i + 1 < n and sql_text[i + 1] == "'":
                buf.append("''")
                i += 2
                continue
            in_quote = not in_quote
            buf.append(ch)
        elif ch == ";" and not in_quote:
            stmt = "".join(buf).strip()
            if stmt:
                statements.append(stmt)
            buf = []
        else:
            buf.append(ch)
        i += 1

    tail = "".join(buf).strip()
    if tail:
        statements.append(tail)
    return statements


def _parse_sql_tuples(values_clause: str) -> list[list[Any]]:
    """Parse a SQL VALUES (...), (...) clause into Python values."""
    rows: list[list[Any]] = []
    i = 0
    n = len(values_clause)

    while i < n:
        while i < n and values_clause[i] != "(":
            i += 1
        if i >= n:
            break
        i += 1  # skip '('
        row: list[Any] = []
        while i < n:
            while i < n and values_clause[i].isspace():
                i += 1
            if i < n and values_clause[i] == ")":
                i += 1
                break
            if i < n and values_clause[i] == "'":
                i += 1
                chars: list[str] = []
                while i < n:
                    if values_clause[i] == "'":
                        if i + 1 < n and values_clause[i + 1] == "'":
                            chars.append("'")
                            i += 2
                            continue
                        i += 1
                        break
                    chars.append(values_clause[i])
                    i += 1
                row.append("".join(chars))
            else:
                start = i
                while i < n and values_clause[i] not in (",", ")"):
                    i += 1
                token = values_clause[start:i].strip()
                upper = token.upper()
                if upper == "NULL":
                    row.append(None)
                elif upper == "TRUE":
                    row.append(1)
                elif upper == "FALSE":
                    row.append(0)
                else:
                    try:
                        row.append(int(token) if "." not in token else float(token))
                    except ValueError:
                        row.append(token)
            while i < n and values_clause[i].isspace():
                i += 1
            if i < n and values_clause[i] == ",":
                i += 1
        rows.append(row)
    return rows


def _sqlite_schema_sql() -> str:
    """Engine 1's 7 normalized tables + 2 views + Engine 3 app tables in SQLite."""
    return """
    PRAGMA foreign_keys = ON;

    CREATE TABLE IF NOT EXISTS organizations (
        organization_id   INTEGER PRIMARY KEY AUTOINCREMENT,
        organization_name TEXT NOT NULL UNIQUE,
        website_url       TEXT NULL,
        created_at        TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at        TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS role_categories (
        category_id   INTEGER PRIMARY KEY AUTOINCREMENT,
        category_name TEXT NOT NULL UNIQUE,
        description   TEXT NULL,
        created_at    TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS locations (
        location_id INTEGER PRIMARY KEY AUTOINCREMENT,
        city        TEXT NOT NULL,
        state       TEXT NULL,
        country     TEXT NOT NULL DEFAULT 'India',
        created_at  TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(city, state, country)
    );

    CREATE TABLE IF NOT EXISTS data_sources (
        source_id    INTEGER PRIMARY KEY AUTOINCREMENT,
        source_name  TEXT NOT NULL UNIQUE,
        source_type  TEXT NOT NULL DEFAULT 'Other',
        base_url     TEXT NULL,
        is_permitted INTEGER NOT NULL DEFAULT 1,
        created_at   TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS skills (
        skill_id   INTEGER PRIMARY KEY AUTOINCREMENT,
        skill_name TEXT NOT NULL UNIQUE,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS internships (
        internship_id       INTEGER PRIMARY KEY AUTOINCREMENT,
        organization_id     INTEGER NOT NULL REFERENCES organizations(organization_id) ON UPDATE CASCADE ON DELETE RESTRICT,
        category_id         INTEGER NULL REFERENCES role_categories(category_id) ON UPDATE CASCADE ON DELETE SET NULL,
        location_id         INTEGER NULL REFERENCES locations(location_id) ON UPDATE CASCADE ON DELETE SET NULL,
        source_id           INTEGER NULL REFERENCES data_sources(source_id) ON UPDATE CASCADE ON DELETE SET NULL,
        external_listing_id TEXT NULL,
        role_title          TEXT NOT NULL,
        description         TEXT NULL,
        work_mode           TEXT NULL CHECK (work_mode IS NULL OR work_mode IN ('Remote', 'Hybrid', 'On-site')),
        duration_weeks      INTEGER NULL CHECK (duration_weeks IS NULL OR (duration_weeks BETWEEN 1 AND 104)),
        stipend_amount      REAL NULL CHECK (stipend_amount IS NULL OR stipend_amount >= 0),
        stipend_currency    TEXT NULL,
        deadline            TEXT NULL,
        application_url     TEXT NULL,
        posted_at           TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at          TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        record_status       TEXT NOT NULL DEFAULT 'Active' CHECK (record_status IN ('Active', 'Expired', 'Inactive')),
        dedup_hash          TEXT NOT NULL UNIQUE
    );

    CREATE TABLE IF NOT EXISTS internship_skills (
        internship_id INTEGER NOT NULL REFERENCES internships(internship_id) ON UPDATE CASCADE ON DELETE CASCADE,
        skill_id      INTEGER NOT NULL REFERENCES skills(skill_id) ON UPDATE CASCADE ON DELETE RESTRICT,
        is_required   INTEGER NOT NULL DEFAULT 1,
        PRIMARY KEY (internship_id, skill_id)
    );

    DROP VIEW IF EXISTS vw_internship_listings;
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
        GROUP_CONCAT(DISTINCT s.skill_name) AS skills_list
    FROM internships i
    INNER JOIN organizations o ON o.organization_id = i.organization_id
    LEFT JOIN role_categories rc ON rc.category_id = i.category_id
    LEFT JOIN locations l ON l.location_id = i.location_id
    INNER JOIN data_sources ds ON ds.source_id = i.source_id
    LEFT JOIN internship_skills isk ON isk.internship_id = i.internship_id
    LEFT JOIN skills s ON s.skill_id = isk.skill_id
    WHERE ds.is_permitted = 1
    GROUP BY
        i.internship_id, i.role_title, o.organization_id, o.organization_name,
        o.website_url, rc.category_id, rc.category_name, l.location_id,
        l.city, l.state, l.country, i.work_mode, i.duration_weeks,
        i.stipend_amount, i.stipend_currency, i.deadline, i.description,
        i.application_url, ds.source_id, ds.source_name, ds.source_type,
        i.external_listing_id, i.posted_at, i.updated_at, i.record_status;

    DROP VIEW IF EXISTS vw_internship_ranking_inputs;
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
        GROUP_CONCAT(DISTINCT CASE WHEN isk.is_required = 1 THEN s.skill_name END) AS required_skills,
        GROUP_CONCAT(DISTINCT CASE WHEN isk.is_required = 0 THEN s.skill_name END) AS preferred_skills,
        COUNT(DISTINCT isk.skill_id) AS skill_count
    FROM internships i
    INNER JOIN organizations o ON o.organization_id = i.organization_id
    LEFT JOIN role_categories rc ON rc.category_id = i.category_id
    LEFT JOIN locations l ON l.location_id = i.location_id
    INNER JOIN data_sources ds ON ds.source_id = i.source_id
    LEFT JOIN internship_skills isk ON isk.internship_id = i.internship_id
    LEFT JOIN skills s ON s.skill_id = isk.skill_id
    WHERE i.record_status = 'Active'
      AND ds.is_permitted = 1
    GROUP BY
        i.internship_id, i.role_title, o.organization_name, rc.category_name,
        l.city, l.state, l.country, i.work_mode, i.duration_weeks,
        i.posted_at, i.updated_at, i.deadline;

    -- Engine 3 extension tables (users, student_profiles, applications)
    CREATE TABLE IF NOT EXISTS app_users (
        email         TEXT PRIMARY KEY,
        name          TEXT NOT NULL,
        password_hash TEXT NOT NULL,
        role          TEXT NOT NULL CHECK (role IN ('student', 'company', 'admin'))
    );

    CREATE TABLE IF NOT EXISTS student_profiles (
        email    TEXT PRIMARY KEY REFERENCES app_users(email) ON DELETE CASCADE,
        name     TEXT NOT NULL DEFAULT '',
        phone    TEXT NOT NULL DEFAULT '',
        college  TEXT NOT NULL DEFAULT '',
        degree   TEXT NOT NULL DEFAULT '',
        skills   TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT ''
    );

    CREATE TABLE IF NOT EXISTS applications (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        internship_id TEXT NOT NULL,
        student       TEXT NOT NULL,
        student_email TEXT NOT NULL DEFAULT '',
        role          TEXT NOT NULL,
        company       TEXT NOT NULL,
        location      TEXT NOT NULL,
        status        TEXT NOT NULL DEFAULT 'Pending' CHECK (status IN ('Pending', 'Selected', 'Rejected')),
        applied_at    TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    );
    """


def _seed_sqlite_from_engine1(conn: sqlite3.Connection) -> None:
    """Load Engine 1's 02_seed_data.sql into SQLite and ensure app demo accounts exist."""
    existing_count = conn.execute("SELECT COUNT(*) FROM internships").fetchone()[0]
    if existing_count == 0 and SEED_SQL_PATH.exists():
        sql_text = SEED_SQL_PATH.read_text(encoding="utf-8")
        insert_pattern = re.compile(
            r"INSERT\s+INTO\s+(\w+)\s*\(([^)]+)\)\s*VALUES\s*(.+)",
            re.IGNORECASE | re.DOTALL,
        )
        for stmt in _split_sql_statements(sql_text):
            match = insert_pattern.match(stmt)
            if not match:
                continue
            table = match.group(1)
            cols = [c.strip() for c in match.group(2).split(",")]
            rows = _parse_sql_tuples(match.group(3))

            if table == "internships":
                col_idx = {c: idx for idx, c in enumerate(cols)}
                cols_with_hash = cols + ["dedup_hash"]
                placeholders = ", ".join(["?"] * len(cols_with_hash))
                sql = f"INSERT INTO internships ({', '.join(cols_with_hash)}) VALUES ({placeholders})"
                for r in rows:
                    d_hash = _compute_dedup_hash(
                        int(r[col_idx["organization_id"]]),
                        str(r[col_idx["role_title"]]),
                        r[col_idx["location_id"]],
                        r[col_idx["work_mode"]],
                        r[col_idx["deadline"]],
                    )
                    conn.execute(sql, r + [d_hash])
            else:
                placeholders = ", ".join(["?"] * len(cols))
                sql = f"INSERT INTO {table} ({', '.join(cols)}) VALUES ({placeholders})"
                conn.executemany(sql, rows)

    # Seed Engine 3 demo users if not present
    demo_users = [
        ("student@example.com", "Amit", generate_password_hash("Student123"), "student"),
        ("recruiter@example.com", "Demo Recruiter", generate_password_hash("Company123"), "company"),
        ("admin@example.com", "System Admin", generate_password_hash("Admin123"), "admin"),
    ]
    for email, name, pw_hash, role in demo_users:
        conn.execute(
            "INSERT OR IGNORE INTO app_users (email, name, password_hash, role) VALUES (?, ?, ?, ?)",
            (email, name, pw_hash, role),
        )

    app_count = conn.execute("SELECT COUNT(*) FROM applications").fetchone()[0]
    if app_count == 0:
        conn.executemany(
            """
            INSERT INTO applications (internship_id, student, student_email, role, company, location, status)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            [
                ("1", "Amit", "student@example.com", "Backend Engineering Intern", "Razorpay", "Bengaluru", "Pending"),
                ("3", "Priya", "", "Junior Data Analyst Intern", "KLE Tech Innovation Hub", "Hubballi", "Selected"),
            ],
        )
    conn.commit()


def _parse_skills_csv(raw: str | None) -> list[str]:
    if not raw:
        return []
    seen: set[str] = set()
    out: list[str] = []
    for item in str(raw).split(","):
        s = item.strip()
        if s and s.lower() not in seen:
            seen.add(s.lower())
            out.append(s)
    return out


def _normalize_internship_row(row: dict[str, Any]) -> dict[str, Any]:
    """Convert an Engine 1 view row into the unified Engine 2 + Engine 3 shape."""
    duration_weeks = row.get("duration_weeks")
    duration_months = round(duration_weeks / 4.0, 1) if duration_weeks else 0
    if duration_months and float(duration_months).is_integer():
        duration_months = int(duration_months)

    skills = _parse_skills_csv(row.get("skills_list"))
    req_skills = _parse_skills_csv(row.get("required_skills"))
    pref_skills = _parse_skills_csv(row.get("preferred_skills"))
    if not skills:
        skills = req_skills + [s for s in pref_skills if s.lower() not in {x.lower() for x in req_skills}]

    city = row.get("city") or ""
    work_mode = row.get("work_mode") or ""
    location_display = city if city else ("Remote" if work_mode == "Remote" else "")

    stipend_raw = row.get("stipend_amount")
    stipend_val = float(stipend_raw) if stipend_raw is not None else None

    duration_text = f"{duration_weeks} Weeks" if duration_weeks else "Flexible"
    if duration_months:
        unit = "Month" if duration_months == 1 else "Months"
        duration_text = f"{duration_months} {unit} ({duration_weeks} wks)"

    return {
        # Unified / Engine 2 fields
        "id": row["internship_id"],
        "title": row["role_title"],
        "role": row["role_title"],
        "company": row["organization_name"],
        "category": row.get("category_name") or "",
        "location": location_display,
        "city": city,
        "state": row.get("state") or "",
        "country": row.get("country") or "",
        "mode": work_mode,
        "durationWeeks": duration_weeks,
        "durationMonths": duration_months,
        "duration": duration_months,
        "durationText": duration_text,
        "skills": skills,
        "requiredSkills": req_skills,
        "preferredSkills": pref_skills,
        "stipend": stipend_val,
        "stipendCurrency": row.get("stipend_currency") or "INR",
        "posted": str(row["posted_at"])[:10] if row.get("posted_at") else "",
        "postedAt": str(row.get("posted_at") or ""),
        "updatedAt": str(row.get("updated_at") or ""),
        "deadline": str(row["deadline"])[:10] if row.get("deadline") else None,
        "url": row.get("application_url") or "",
        "description": row.get("description") or "No description provided.",
        "sourceName": row.get("source_name") or "",
        "recordStatus": row.get("record_status") or "Active",
    }


def _try_mysql_connect():
    """Attempt MySQL connection if configured and a driver is installed."""
    backend = os.environ.get("DB_BACKEND", "").strip().lower()
    if backend not in ("mysql", "auto"):
        return None
    host = os.environ.get("MYSQL_HOST", "127.0.0.1")
    port = int(os.environ.get("MYSQL_PORT", "3306"))
    user = os.environ.get("MYSQL_USER", "root")
    password = os.environ.get("MYSQL_PASSWORD", "")
    database = os.environ.get("MYSQL_DATABASE", "internship_search_db")

    try:
        import mysql.connector  # type: ignore

        return mysql.connector.connect(
            host=host, port=port, user=user, password=password, database=database
        )
    except Exception:
        pass

    try:
        import pymysql  # type: ignore

        return pymysql.connect(
            host=host,
            port=port,
            user=user,
            password=password,
            database=database,
            cursorclass=pymysql.cursors.DictCursor,
        )
    except Exception:
        return None


class DatabaseEngine:
    """Unified Engine 1 data access facade (MySQL 8.0 or Engine-1 SQLite)."""

    def __init__(self) -> None:
        self.backend_name = "sqlite"
        mysql_conn = _try_mysql_connect()
        if mysql_conn is not None:
            mysql_conn.close()
            self.backend_name = "mysql"
        else:
            self._init_sqlite()

    def _sqlite_conn(self) -> sqlite3.Connection:
        conn = sqlite3.connect(SQLITE_DB_PATH)
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA foreign_keys = ON")
        return conn

    def _init_sqlite(self) -> None:
        with self._sqlite_conn() as conn:
            conn.executescript(_sqlite_schema_sql())
            _seed_sqlite_from_engine1(conn)

    # ------------------------------------------------------------------
    # Internships (Engine 1 Views & Normalized Inserts)
    # ------------------------------------------------------------------
    def get_active_internships(self) -> list[dict[str, Any]]:
        query = """
            SELECT
                v.internship_id,
                v.role_title,
                v.organization_name,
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
                v.source_name,
                v.posted_at,
                v.updated_at,
                v.record_status,
                v.skills_list,
                r.required_skills,
                r.preferred_skills
            FROM vw_internship_listings v
            INNER JOIN vw_internship_ranking_inputs r
                ON r.internship_id = v.internship_id
            WHERE v.record_status = 'Active'
            ORDER BY v.posted_at DESC, v.internship_id ASC
        """
        if self.backend_name == "mysql":
            conn = _try_mysql_connect()
            if conn is not None:
                try:
                    cur = conn.cursor(dictionary=True) if hasattr(conn, "cursor") else conn.cursor()
                    cur.execute(query)
                    rows = cur.fetchall()
                    return [_normalize_internship_row(dict(row)) for row in rows]
                finally:
                    conn.close()

        with self._sqlite_conn() as conn:
            rows = conn.execute(query).fetchall()
            return [_normalize_internship_row(dict(row)) for row in rows]

    def get_filter_options(self) -> dict[str, list[str]]:
        listings = self.get_active_internships()
        roles = sorted({item["title"] for item in listings if item["title"]})
        categories = sorted({item["category"] for item in listings if item["category"]})
        locations = sorted({item["city"] for item in listings if item["city"]})
        skills = sorted({s for item in listings for s in item["skills"]})
        modes = sorted({item["mode"] for item in listings if item["mode"]})
        return {
            "roles": roles,
            "categories": categories,
            "locations": locations,
            "skills": skills,
            "modes": modes,
        }

    def publish_internship(
        self,
        title: str,
        company: str,
        location: str,
        skills_csv: str,
        duration_text: str,
        mode: str,
        description: str,
        category_name: str = "Software Development",
        stipend_amount: float | None = None,
        deadline: str | None = None,
        application_url: str | None = None,
    ) -> tuple[bool, str, dict[str, Any] | None]:
        """Insert a recruiter-posted internship into Engine 1's normalized tables."""
        # Convert duration string (e.g. "3 Months" or "12 Weeks" or "3") -> weeks
        duration_weeks: int | None = None
        num_match = re.search(r"(\d+)", duration_text or "")
        if num_match:
            val = int(num_match.group(1))
            if "week" in (duration_text or "").lower():
                duration_weeks = max(1, min(104, val))
            else:
                duration_weeks = max(1, min(104, val * 4))

        if not deadline:
            deadline = (date.today() + timedelta(days=45)).isoformat()

        skills_list = _parse_skills_csv(skills_csv)
        now_str = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

        with self._sqlite_conn() as conn:
            # 1. Organization
            org_row = conn.execute(
                "SELECT organization_id FROM organizations WHERE LOWER(TRIM(organization_name)) = LOWER(TRIM(?))",
                (company,),
            ).fetchone()
            if org_row:
                org_id = org_row["organization_id"]
            else:
                cur = conn.execute(
                    "INSERT INTO organizations (organization_name) VALUES (?)",
                    (company.strip(),),
                )
                org_id = cur.lastrowid

            # 2. Category
            cat_row = conn.execute(
                "SELECT category_id FROM role_categories WHERE LOWER(TRIM(category_name)) = LOWER(TRIM(?))",
                (category_name,),
            ).fetchone()
            if cat_row:
                cat_id = cat_row["category_id"]
            else:
                cur = conn.execute(
                    "INSERT INTO role_categories (category_name) VALUES (?)",
                    (category_name.strip(),),
                )
                cat_id = cur.lastrowid

            # 3. Location (if not purely Remote)
            loc_id = None
            clean_city = location.strip()
            if clean_city and clean_city.lower() != "remote":
                loc_row = conn.execute(
                    "SELECT location_id FROM locations WHERE LOWER(TRIM(city)) = LOWER(TRIM(?))",
                    (clean_city,),
                ).fetchone()
                if loc_row:
                    loc_id = loc_row["location_id"]
                else:
                    cur = conn.execute(
                        "INSERT INTO locations (city, state, country) VALUES (?, NULL, 'India')",
                        (clean_city,),
                    )
                    loc_id = cur.lastrowid

            # 4. Data source ("Company Career Portal")
            src_row = conn.execute(
                "SELECT source_id FROM data_sources WHERE is_permitted = 1 ORDER BY source_id ASC LIMIT 1"
            ).fetchone()
            src_id = src_row["source_id"] if src_row else 1

            # 5. Deduplication hash check (Engine 1 RULE)
            dedup_hash = _compute_dedup_hash(org_id, title, loc_id, mode, deadline)
            dup = conn.execute(
                "SELECT internship_id FROM internships WHERE dedup_hash = ?",
                (dedup_hash,),
            ).fetchone()
            if dup:
                return False, "A duplicate internship with the same role, company, location, mode, and deadline already exists.", None

            stipend_currency = "INR" if stipend_amount is not None else None
            cur = conn.execute(
                """
                INSERT INTO internships (
                    organization_id, category_id, location_id, source_id,
                    role_title, description, work_mode, duration_weeks,
                    stipend_amount, stipend_currency, deadline, application_url,
                    posted_at, updated_at, record_status, dedup_hash
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'Active', ?)
                """,
                (
                    org_id,
                    cat_id,
                    loc_id,
                    src_id,
                    re.sub(r"\s+", " ", title.strip()),
                    description.strip(),
                    mode,
                    duration_weeks,
                    stipend_amount,
                    stipend_currency,
                    deadline,
                    application_url,
                    now_str,
                    now_str,
                    dedup_hash,
                ),
            )
            internship_id = cur.lastrowid

            # 6. Skills bridge
            for skill_name in skills_list:
                s_row = conn.execute(
                    "SELECT skill_id FROM skills WHERE LOWER(TRIM(skill_name)) = LOWER(TRIM(?))",
                    (skill_name,),
                ).fetchone()
                if s_row:
                    skill_id = s_row["skill_id"]
                else:
                    s_cur = conn.execute(
                        "INSERT INTO skills (skill_name) VALUES (?)",
                        (skill_name,),
                    )
                    skill_id = s_cur.lastrowid
                conn.execute(
                    "INSERT OR IGNORE INTO internship_skills (internship_id, skill_id, is_required) VALUES (?, ?, 1)",
                    (internship_id, skill_id),
                )
            conn.commit()

        created = next(
            (item for item in self.get_active_internships() if item["id"] == internship_id),
            None,
        )
        return True, "Internship published successfully!", created

    # ------------------------------------------------------------------
    # Auth, Profiles, Applications & Admin Overview (Engine 3 Persistence)
    # ------------------------------------------------------------------
    def authenticate_user(self, email: str, password: str, selected_role: str) -> tuple[bool, str, dict[str, str] | None, int]:
        with self._sqlite_conn() as conn:
            user = conn.execute(
                "SELECT email, name, password_hash, role FROM app_users WHERE email = ?",
                (email.strip().lower(),),
            ).fetchone()
        if user is None or not check_password_hash(user["password_hash"], password):
            return False, "Invalid email or password", None, 401
        if user["role"] != selected_role:
            return False, "Wrong role selected", None, 403
        return True, "Login successful", {"email": user["email"], "name": user["name"], "role": user["role"]}, 200

    def get_student_profile(self, email: str) -> dict[str, str]:
        with self._sqlite_conn() as conn:
            row = conn.execute(
                "SELECT name, phone, college, degree, skills, location FROM student_profiles WHERE email = ?",
                (email,),
            ).fetchone()
        if row:
            return dict(row)
        return {
            "name": "",
            "phone": "",
            "college": "",
            "degree": "",
            "skills": "",
            "location": "",
        }

    def save_student_profile(self, email: str, profile: dict[str, str]) -> None:
        with self._sqlite_conn() as conn:
            conn.execute(
                """
                INSERT INTO student_profiles (email, name, phone, college, degree, skills, location)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(email) DO UPDATE SET
                    name = excluded.name,
                    phone = excluded.phone,
                    college = excluded.college,
                    degree = excluded.degree,
                    skills = excluded.skills,
                    location = excluded.location
                """,
                (
                    email,
                    profile.get("name", ""),
                    profile.get("phone", ""),
                    profile.get("college", ""),
                    profile.get("degree", ""),
                    profile.get("skills", ""),
                    profile.get("location", ""),
                ),
            )
            conn.commit()

    def get_applications(self, student_email: str | None = None) -> list[dict[str, Any]]:
        with self._sqlite_conn() as conn:
            if student_email:
                rows = conn.execute(
                    """
                    SELECT id, internship_id, student, student_email, role, company, location, status
                    FROM applications
                    WHERE student_email = ? OR student_email = ''
                    ORDER BY id DESC
                    """,
                    (student_email,),
                ).fetchall()
            else:
                rows = conn.execute(
                    "SELECT id, internship_id, student, student_email, role, company, location, status FROM applications ORDER BY id DESC"
                ).fetchall()
            return [dict(r) for r in rows]

    def create_application(
        self, student_email: str, internship_id: str, role: str, company: str, location: str
    ) -> tuple[bool, str, dict[str, Any] | None, int]:
        with self._sqlite_conn() as conn:
            dup = conn.execute(
                "SELECT id FROM applications WHERE student_email = ? AND internship_id = ?",
                (student_email, internship_id),
            ).fetchone()
            if dup:
                return False, "You have already applied for this internship.", None, 409

            profile = self.get_student_profile(student_email)
            student_name = profile.get("name") or student_email.split("@")[0]

            cur = conn.execute(
                """
                INSERT INTO applications (internship_id, student, student_email, role, company, location, status)
                VALUES (?, ?, ?, ?, ?, ?, 'Pending')
                """,
                (internship_id, student_name, student_email, role, company, location),
            )
            app_id = cur.lastrowid
            conn.commit()
            row = conn.execute(
                "SELECT id, internship_id, student, student_email, role, company, location, status FROM applications WHERE id = ?",
                (app_id,),
            ).fetchone()
            return True, "Application submitted successfully!", dict(row), 201

    def update_application_status(self, application_id: int, new_status: str) -> tuple[bool, str, dict[str, Any] | None, int]:
        with self._sqlite_conn() as conn:
            row = conn.execute("SELECT id FROM applications WHERE id = ?", (application_id,)).fetchone()
            if not row:
                return False, "Application not found.", None, 404
            conn.execute("UPDATE applications SET status = ? WHERE id = ?", (new_status, application_id))
            conn.commit()
            updated = conn.execute(
                "SELECT id, internship_id, student, student_email, role, company, location, status FROM applications WHERE id = ?",
                (application_id,),
            ).fetchone()
            return True, "Application status updated successfully!", dict(updated), 200

    def get_admin_overview(self) -> dict[str, Any]:
        with self._sqlite_conn() as conn:
            students = [
                dict(r)
                for r in conn.execute("SELECT name, email FROM app_users WHERE role = 'student'").fetchall()
            ]
            companies = [
                dict(r)
                for r in conn.execute("SELECT name, email FROM app_users WHERE role = 'company'").fetchall()
            ]
        return {
            "students": students,
            "companies": companies,
            "internships": self.get_active_internships(),
            "applications": self.get_applications(),
        }
