import heapq
import json
import math
import os
import re
import shutil
import subprocess
import sys
from datetime import datetime
from functools import wraps
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent
APP_ROOT = BACKEND_DIR.parent
FRONTEND_DIR = APP_ROOT / "frontend"
PROJECT_ROOT = APP_ROOT.parent.parent
ENGINE2_JS_PATH = PROJECT_ROOT / "Engine2" / "engine2_logic_and_rules.js"
BUNDLED_SITE_PACKAGES = APP_ROOT / "venv" / "Lib" / "site-packages"

try:
    from flask import Flask, abort, jsonify, request, send_from_directory, session
    from flask_cors import CORS
except ImportError:
    if BUNDLED_SITE_PACKAGES.exists():
        site_str = str(BUNDLED_SITE_PACKAGES)
        if site_str not in sys.path:
            sys.path.append(site_str)
        existing_pp = os.environ.get("PYTHONPATH", "")
        if site_str not in existing_pp.split(os.pathsep):
            os.environ["PYTHONPATH"] = os.pathsep.join(
                [p for p in [existing_pp, site_str] if p]
            )
    from flask import Flask, abort, jsonify, request, send_from_directory, session
    from flask_cors import CORS

from db_engine import DatabaseEngine

app = Flask(__name__, static_folder=None)

# SESSION CONFIGURATION
app.secret_key = os.environ.get("FLASK_SECRET_KEY", "internship_project_demo_secret_key")
app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
app.config["SESSION_COOKIE_HTTPONLY"] = True
app.config["SESSION_COOKIE_SECURE"] = False

# FRONTEND CONNECTION (same-origin + optional local dev ports)
CORS(
    app,
    supports_credentials=True,
    origins=[
        "http://127.0.0.1:5000",
        "http://localhost:5000",
        "http://127.0.0.1:5500",
        "http://localhost:5500",
    ],
)

# INITIALIZE ENGINE 1 DATABASE ADAPTER
db = DatabaseEngine()


# ROLE-BASED ACCESS PROTECTION
def role_required(required_role):
    def decorator(function):
        @wraps(function)
        def wrapper(*args, **kwargs):
            if "email" not in session:
                return jsonify({"success": False, "message": "Please login first"}), 401
            if session.get("role") != required_role:
                return jsonify({"success": False, "message": "Access denied"}), 403
            return function(*args, **kwargs)

        return wrapper

    return decorator


# ---------------------------------------------------------------------------
# ENGINE 2 BRIDGE (Runs Engine2/engine2_logic_and_rules.js via Node or Python fallback)
# ---------------------------------------------------------------------------
def _run_engine2_via_node(records, query):
    node_bin = shutil.which("node")
    if not node_bin or not ENGINE2_JS_PATH.exists():
        return None
    runner = (
        "const fs = require('fs');"
        "const e2 = require(process.argv[1]);"
        "const input = JSON.parse(fs.readFileSync(0, 'utf8'));"
        "const out = e2.evaluateAndRank(input.records, input.query);"
        "process.stdout.write(JSON.stringify(out));"
    )
    payload = json.dumps({"records": records, "query": query})
    try:
        proc = subprocess.run(
            [node_bin, "-e", runner, str(ENGINE2_JS_PATH)],
            input=payload,
            text=True,
            capture_output=True,
            timeout=5,
            check=True,
        )
        return json.loads(proc.stdout)
    except Exception:
        return None


def _run_engine2_python_fallback(records, query):
    """Exact Python mirror of Engine 2 Rules 1-4 when Node.js is not installed."""
    weights = {"skill": 40, "role": 20, "location": 15, "mode": 10, "duration": 10, "fresh": 5}

    def low(s):
        return str(s or "").lower().strip()

    def tokens(t):
        return [x for x in re.split(r"[^a-z0-9+#.]+", low(t)) if len(x) > 1]

    def days_from_now(d):
        if not d:
            return None
        try:
            dt = datetime.strptime(str(d)[:10], "%Y-%m-%d")
            return round((dt - datetime.now()).total_seconds() / 86400.0)
        except ValueError:
            return None

    q = {
        "keyword": query.get("keyword", ""),
        "role": query.get("role", ""),
        "skills": query.get("skills") or [],
        "skill": query.get("skill", ""),
        "location": query.get("location", ""),
        "mode": query.get("mode", ""),
        "duration": query.get("duration") or 0,
        "strict": bool(query.get("strict", False)),
        "sort": query.get("sort", "score"),
    }

    seen = set()
    scored = []
    duplicates_removed = 0
    rejected_count = 0

    for it in records:
        dup_key = low(f"{it.get('title', '')}|{it.get('company', '')}|{it.get('location', '')}")
        if dup_key in seen:
            duplicates_removed += 1
            continue
        seen.add(dup_key)

        dl = days_from_now(it.get("deadline"))
        if dl is not None and dl < 0:
            rejected_count += 1
            continue

        skills_arr = it.get("skills") or []
        kw_words = tokens(q["keyword"])
        if kw_words:
            blob = low(" ".join([
                it.get("title", ""),
                it.get("company", ""),
                it.get("category", ""),
                " ".join(skills_arr),
                it.get("description", ""),
            ]))
            if not any(w in blob for w in kw_words):
                rejected_count += 1
                continue

        if q["role"]:
            role_target = low(f"{it.get('title', '')} {it.get('category', '')}")
            if low(q["role"]) not in role_target:
                rejected_count += 1
                continue

        if q["strict"]:
            if q["location"] and low(it.get("location")) != low(q["location"]):
                rejected_count += 1
                continue
            if q["mode"] and low(it.get("mode")) != low(q["mode"]):
                rejected_count += 1
                continue
            if q["duration"] and float(it.get("durationMonths") or 0) != float(q["duration"]):
                rejected_count += 1
                continue
            if q["skill"] and not any(low(s) == low(q["skill"]) for s in skills_arr):
                rejected_count += 1
                continue

        # RULE 3: Score components
        v = {}
        role_words = tokens(" ".join([x for x in [q["keyword"], q["role"]] if x]))
        if role_words:
            s_acc = 0.0
            title_cat = low(f"{it.get('title', '')} {it.get('category', '')}")
            other_txt = low(" ".join([it.get("company", ""), " ".join(skills_arr), it.get("description", "")]))
            for w in role_words:
                if w in title_cat:
                    s_acc += 1.0
                elif w in other_txt:
                    s_acc += 0.5
            v["role"] = s_acc / len(role_words)

        q_skills = [low(s) for s in q["skills"] if low(s)]
        if q_skills and skills_arr:
            v["skill"] = sum(1 for s in skills_arr if low(s) in q_skills) / len(skills_arr)

        if q["location"]:
            if it.get("location") and low(it.get("location")) == low(q["location"]):
                v["location"] = 1.0
            elif low(it.get("mode")) == "remote":
                v["location"] = 0.6
            elif it.get("location"):
                v["location"] = 0.0

        if q["mode"] and it.get("mode"):
            v["mode"] = 1.0 if low(it.get("mode")) == low(q["mode"]) else 0.0

        if q["duration"] and (it.get("durationMonths") or 0) > 0:
            v["duration"] = max(0.0, 1.0 - abs(float(it["durationMonths"]) - float(q["duration"])) / 3.0)

        age = days_from_now(it.get("posted"))
        if age is not None or dl is not None:
            recency_part = max(0.0, 1.0 - abs(age) / 45.0) * 0.5 if age is not None else 0.25
            deadline_part = (0.5 if dl <= 14 else 0.25) if dl is not None else 0.25
            v["fresh"] = recency_part + deadline_part

        total_w = sum(weights[k] for k in v)
        if total_w:
            parts = [
                {"name": k, "value": v[k], "weight": weights[k], "points": (v[k] * weights[k] / total_w) * 100.0}
                for k in v
            ]
            score = round(sum(p["points"] for p in parts), 2)
        else:
            parts = []
            score = 0.0

        enriched = dict(it)
        enriched["daysLeft"] = dl
        enriched["score"] = score
        enriched["parts"] = parts
        scored.append(enriched)

    # RULE 4: Heap-ordered results
    sort_by = q["sort"]

    def sort_key(item):
        eff_days = item["daysLeft"] if item["daysLeft"] is not None else 999999
        if sort_by == "deadline":
            return (eff_days, -item["score"])
        if sort_by == "new":
            try:
                ts = datetime.strptime(str(item.get("posted") or "1970-01-01")[:10], "%Y-%m-%d").timestamp()
            except ValueError:
                ts = 0.0
            return (-ts, -item["score"])
        if sort_by == "stipend":
            return (-(item.get("stipend") or 0), -item["score"])
        if sort_by == "duration":
            return (item.get("durationMonths") or 999999, -item["score"])
        return (-item["score"], eff_days)

    heap = []
    for idx, item in enumerate(scored):
        heapq.heappush(heap, (sort_key(item), idx, item))
    ranked = [heapq.heappop(heap)[2] for _ in range(len(heap))]

    return {
        "results": ranked,
        "duplicatesRemoved": duplicates_removed,
        "rejectedCount": rejected_count,
    }


def evaluate_with_engine2(records, query):
    node_out = _run_engine2_via_node(records, query)
    if node_out is not None:
        return node_out, "node"
    return _run_engine2_python_fallback(records, query), "python-fallback"


# ---------------------------------------------------------------------------
# FRONTEND & ENGINE 2 STATIC ROUTES (Prevents "URL not found" on py app.py)
# ---------------------------------------------------------------------------
@app.route("/", methods=["GET"])
def serve_home():
    return send_from_directory(FRONTEND_DIR, "index.html")


@app.route("/page2", methods=["GET"])
@app.route("/page2/", methods=["GET"])
def serve_page2():
    return send_from_directory(FRONTEND_DIR / "page2", "index.html")


@app.route("/page3", methods=["GET"])
@app.route("/page3/", methods=["GET"])
def serve_page3():
    return send_from_directory(FRONTEND_DIR / "page3", "index.html")


@app.route("/login", methods=["GET"])
def serve_login_alias():
    return send_from_directory(FRONTEND_DIR, "login.html")


@app.route("/company", methods=["GET"])
def serve_company_alias():
    return send_from_directory(FRONTEND_DIR, "company.html")


@app.route("/admin", methods=["GET"])
def serve_admin_alias():
    return send_from_directory(FRONTEND_DIR, "admin.html")


@app.route("/engine2/engine2_logic_and_rules.js", methods=["GET"])
def serve_engine2_js():
    return send_from_directory(ENGINE2_JS_PATH.parent, ENGINE2_JS_PATH.name)


@app.route("/<path:filename>", methods=["GET"])
def serve_frontend_files(filename):
    if filename.startswith("api/"):
        abort(404)
    target = (FRONTEND_DIR / filename).resolve()
    if target.is_file() and str(target).startswith(str(FRONTEND_DIR.resolve())):
        return send_from_directory(FRONTEND_DIR, filename)
    abort(404)


# ---------------------------------------------------------------------------
# AUTHENTICATION & HEALTH APIs
# ---------------------------------------------------------------------------
@app.route("/api/login", methods=["POST"])
def login():
    data = request.get_json(silent=True) or {}
    email = data.get("email", "").strip().lower()
    password = data.get("password", "")
    selected_role = data.get("role", "").strip()

    ok, msg, user, status = db.authenticate_user(email, password, selected_role)
    if not ok or user is None:
        return jsonify({"success": False, "message": msg}), status

    session.clear()
    session["email"] = user["email"]
    session["role"] = user["role"]

    return jsonify({"success": True, "message": msg, "role": user["role"]}), 200


@app.route("/api/me", methods=["GET"])
def current_user():
    if "email" not in session:
        return jsonify({"success": False, "message": "Please login first"}), 401
    return jsonify({"success": True, "email": session["email"], "role": session["role"]}), 200


@app.route("/api/logout", methods=["POST"])
def logout():
    session.clear()
    return jsonify({"success": True, "message": "Logged out successfully"}), 200


@app.route("/api/health", methods=["GET"])
def health():
    return jsonify({
        "success": True,
        "message": "Integrated Internship Search & Ranking System is running",
        "database_backend": db.backend_name,
        "engine2_present": ENGINE2_JS_PATH.exists(),
    }), 200


# ---------------------------------------------------------------------------
# INTERNSHIP SEARCH & RANKING APIs (Engine 1 + Engine 2)
# ---------------------------------------------------------------------------
@app.route("/api/internships", methods=["GET"])
def get_published_internships():
    internships = db.get_active_internships()
    filters = db.get_filter_options()
    return jsonify({
        "success": True,
        "backend": db.backend_name,
        "internships": internships,
        "filters": filters,
    }), 200


@app.route("/api/internships/search", methods=["GET", "POST"])
def search_and_rank_internships():
    if request.method == "POST":
        payload = request.get_json(silent=True) or {}
    else:
        raw_skills = request.args.get("skills", "")
        payload = {
            "keyword": request.args.get("keyword", ""),
            "role": request.args.get("role", ""),
            "skills": [s.strip() for s in raw_skills.split(",") if s.strip()],
            "skill": request.args.get("skill", ""),
            "location": request.args.get("location", ""),
            "mode": request.args.get("mode", ""),
            "duration": request.args.get("duration", 0),
            "strict": request.args.get("strict", "false").lower() == "true",
            "sort": request.args.get("sort", "score"),
        }

    # Auto-enrich with logged-in student's profile skills/location if omitted
    if session.get("role") == "student" and session.get("email"):
        profile = db.get_student_profile(session["email"])
        if not payload.get("skills") and profile.get("skills"):
            payload["skills"] = [s.strip() for s in profile["skills"].split(",") if s.strip()]
        if not payload.get("location") and profile.get("location"):
            payload["location"] = profile["location"]

    records = db.get_active_internships()
    ranked_data, engine2_mode = evaluate_with_engine2(records, payload)
    return jsonify({
        "success": True,
        "database_backend": db.backend_name,
        "engine2_mode": engine2_mode,
        "duplicatesRemoved": ranked_data.get("duplicatesRemoved", 0),
        "rejectedCount": ranked_data.get("rejectedCount", 0),
        "internships": ranked_data.get("results", []),
    }), 200


# ---------------------------------------------------------------------------
# STUDENT APPLICATIONS & PROFILE APIs
# ---------------------------------------------------------------------------
@app.route("/api/applications", methods=["GET"])
@role_required("student")
def get_applications():
    student_apps = db.get_applications(student_email=session["email"])
    return jsonify({"success": True, "applications": student_apps}), 200


@app.route("/api/applications", methods=["POST"])
@role_required("student")
def apply_for_internship():
    data = request.get_json(silent=True) or {}
    internship_id = str(data.get("internship_id", "")).strip()
    title = data.get("role", "").strip()
    company = data.get("company", "").strip()
    location = data.get("location", "").strip() or "Remote"

    if not all([internship_id, title, company]):
        return jsonify({"success": False, "message": "Missing internship details."}), 400

    ok, msg, created, status = db.create_application(
        session["email"], internship_id, title, company, location
    )
    if not ok:
        return jsonify({"success": False, "message": msg}), status
    return jsonify({"success": True, "message": msg, "application": created}), status


@app.route("/api/student/profile", methods=["GET"])
@role_required("student")
def get_student_profile():
    profile = db.get_student_profile(session["email"])
    return jsonify({"success": True, "profile": profile}), 200


@app.route("/api/student/profile", methods=["POST"])
@role_required("student")
def save_student_profile():
    data = request.get_json(silent=True) or {}
    profile = {
        "name": data.get("name", "").strip(),
        "phone": data.get("phone", "").strip(),
        "college": data.get("college", "").strip(),
        "degree": data.get("degree", "").strip(),
        "skills": data.get("skills", "").strip(),
        "location": data.get("location", "").strip(),
    }
    db.save_student_profile(session["email"], profile)
    return jsonify({"success": True, "message": "Profile saved successfully!"}), 200


# ---------------------------------------------------------------------------
# COMPANY & ADMIN APIs
# ---------------------------------------------------------------------------
@app.route("/api/company/applications", methods=["GET"])
@role_required("company")
def company_applications():
    return jsonify({"success": True, "applications": db.get_applications()}), 200


@app.route("/api/company/applications/<int:application_id>/status", methods=["PUT"])
@role_required("company")
def update_application_status(application_id):
    data = request.get_json(silent=True) or {}
    new_status = data.get("status", "").strip()
    if new_status not in ("Pending", "Selected", "Rejected"):
        return jsonify({"success": False, "message": "Invalid application status."}), 400

    ok, msg, updated, status = db.update_application_status(application_id, new_status)
    if not ok:
        return jsonify({"success": False, "message": msg}), status
    return jsonify({"success": True, "message": msg, "application": updated}), status


@app.route("/api/company/internships", methods=["POST"])
@role_required("company")
def publish_internship():
    data = request.get_json(silent=True) or {}

    title = data.get("title", "").strip()
    company = data.get("company", "").strip()
    location = data.get("location", "").strip()
    skills = data.get("skills", "").strip()
    duration = data.get("duration", "").strip()
    mode = data.get("mode", "").strip()
    description = data.get("description", "").strip()

    if not all([title, company, location, skills, duration, mode, description]):
        return jsonify({"success": False, "message": "Please fill in all internship details."}), 400

    if mode not in ("Remote", "On-site", "Hybrid"):
        return jsonify({"success": False, "message": "Please select a valid work mode."}), 400

    ok, msg, created = db.publish_internship(
        title=title,
        company=company,
        location=location,
        skills_csv=skills,
        duration_text=duration,
        mode=mode,
        description=description,
    )
    if not ok:
        return jsonify({"success": False, "message": msg}), 409

    return jsonify({"success": True, "message": msg, "internship": created}), 201


@app.route("/api/admin/overview", methods=["GET"])
@role_required("admin")
def admin_overview():
    overview = db.get_admin_overview()
    return jsonify({"success": True, **overview}), 200


# RUN FLASK SERVER
if __name__ == "__main__":
    print("\n========================================================")
    print("  Internship Openings Search & Ranking System (Integrated)")
    print("  Open in Chrome: http://127.0.0.1:5000/")
    print("========================================================\n")
    app.run(host="127.0.0.1", port=5000, debug=True)
