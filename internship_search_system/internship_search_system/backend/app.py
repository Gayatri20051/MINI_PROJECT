
from flask import Flask, jsonify, request, session
from flask_cors import CORS
from functools import wraps
from werkzeug.security import generate_password_hash, check_password_hash

app = Flask(__name__)

# SESSION CONFIGURATION
app.secret_key = "internship_project_demo_secret_key"
app.config["SESSION_COOKIE_SAMESITE"] = "Lax"
app.config["SESSION_COOKIE_HTTPONLY"] = True
app.config["SESSION_COOKIE_SECURE"] = False

# FRONTEND CONNECTION
CORS(
    app,
    supports_credentials=True,
    origins=[
        "http://127.0.0.1:5500",
        "http://localhost:5500"
    ]
)

# DEMO USER ACCOUNTS
users = {
    "student@example.com": {
        "password": generate_password_hash("Student123"),
        "role": "student"
    },
    "recruiter@example.com": {
        "password": generate_password_hash("Company123"),
        "role": "company"
    },
    "admin@example.com": {
        "password": generate_password_hash("Admin123"),
        "role": "admin"
    }
}

# SHARED APPLICATIONS DATA
applications = [
    {
        "id": 1,
        "student": "Amit",
        "role": "Frontend Developer Intern",
        "company": "ABC Technologies",
        "location": "Bengaluru",
        "status": "Pending"
    },
    {
        "id": 2,
        "student": "Priya",
        "role": "Python Developer Intern",
        "company": "Tech Solutions",
        "location": "Hubballi",
        "status": "Selected"
    }
]

# INTERNSHIP DATA
internships = [
    {
        "id": 1,
        "title": "Frontend Developer Intern",
        "company": "ABC Technologies",
        "location": "Bengaluru",
        "skills": "HTML, CSS, JavaScript",
        "duration": "3 Months",
        "mode": "Hybrid",
        "description": "Work on frontend development projects."
    },
    {
        "id": 2,
        "title": "Python Developer Intern",
        "company": "Tech Solutions",
        "location": "Hubballi",
        "skills": "Python",
        "duration": "3 Months",
        "mode": "On-site",
        "description": "Work on Python development projects."
    }
]

# STUDENT PROFILE DATA
student_profiles = {}


# ROLE-BASED ACCESS PROTECTION
def role_required(required_role):

    def decorator(function):

        @wraps(function)
        def wrapper(*args, **kwargs):

            if "email" not in session:
                return jsonify({
                    "success": False,
                    "message": "Please login first"
                }), 401

            if session.get("role") != required_role:
                return jsonify({
                    "success": False,
                    "message": "Access denied"
                }), 403

            return function(*args, **kwargs)

        return wrapper

    return decorator


# LOGIN API
@app.route("/api/login", methods=["POST"])
def login():

    data = request.get_json(silent=True) or {}

    email = data.get("email", "").strip().lower()
    password = data.get("password", "")
    selected_role = data.get("role", "")

    user = users.get(email)

    if user is None or not check_password_hash(
        user["password"], password
    ):
        return jsonify({
            "success": False,
            "message": "Invalid email or password"
        }), 401

    if user["role"] != selected_role:
        return jsonify({
            "success": False,
            "message": "Wrong role selected"
        }), 403

    session.clear()
    session["email"] = email
    session["role"] = user["role"]

    return jsonify({
        "success": True,
        "message": "Login successful",
        "role": user["role"]
    }), 200


# CHECK LOGGED-IN USER
@app.route("/api/me", methods=["GET"])
def current_user():

    if "email" not in session:
        return jsonify({
            "success": False,
            "message": "Please login first"
        }), 401

    return jsonify({
        "success": True,
        "email": session["email"],
        "role": session["role"]
    }), 200


# LOGOUT API
@app.route("/api/logout", methods=["POST"])
def logout():

    session.clear()

    return jsonify({
        "success": True,
        "message": "Logged out successfully"
    }), 200


# HEALTH CHECK API
@app.route("/api/health", methods=["GET"])
def health():

    return jsonify({
        "success": True,
        "message": "Internship Search System API is running"
    }), 200


# STUDENT APPLICATIONS API - VIEW APPLICATIONS
@app.route("/api/applications", methods=["GET"])
@role_required("student")
def get_applications():

    student_email = session["email"]

    student_applications = [
        application for application in applications
        if application.get("student_email") == student_email
        or "student_email" not in application
    ]

    return jsonify({
        "success": True,
        "applications": student_applications
    }), 200


# STUDENT - APPLY FOR AN INTERNSHIP
@app.route("/api/applications", methods=["POST"])
@role_required("student")
def apply_for_internship():

    data = request.get_json(silent=True) or {}

    internship_id = str(data.get("internship_id", "")).strip()
    title = data.get("role", "").strip()
    company = data.get("company", "").strip()
    location = data.get("location", "").strip()

    if not all([internship_id, title, company, location]):
        return jsonify({
            "success": False,
            "message": "Missing internship details."
        }), 400

    student_email = session["email"]

    # PREVENT DUPLICATE APPLICATIONS
    for application in applications:
        if (
            application.get("student_email") == student_email
            and str(application.get("internship_id")) == internship_id
        ):
            return jsonify({
                "success": False,
                "message": "You have already applied for this internship."
            }), 409

    profile = student_profiles.get(student_email, {})
    student_name = profile.get("name") or student_email.split("@")[0]

    new_application = {
        "id": max(
            (item["id"] for item in applications),
            default=0
        ) + 1,
        "internship_id": internship_id,
        "student": student_name,
        "student_email": student_email,
        "role": title,
        "company": company,
        "location": location,
        "status": "Pending"
    }

    applications.append(new_application)

    return jsonify({
        "success": True,
        "message": "Application submitted successfully!",
        "application": new_application
    }), 201


# COMPANY - UPDATE APPLICATION STATUS
@app.route("/api/company/applications/<int:application_id>/status", methods=["PUT"])
@role_required("company")
def update_application_status(application_id):

    data = request.get_json(silent=True) or {}
    new_status = data.get("status", "").strip()

    allowed_statuses = ["Pending", "Selected", "Rejected"]

    if new_status not in allowed_statuses:
        return jsonify({
            "success": False,
            "message": "Invalid application status."
        }), 400

    for application in applications:

        if application["id"] == application_id:

            application["status"] = new_status

            return jsonify({
                "success": True,
                "message": "Application status updated successfully!",
                "application": application
            }), 200

    return jsonify({
        "success": False,
        "message": "Application not found."
    }), 404


# STUDENT PROFILE - GET
@app.route("/api/student/profile", methods=["GET"])
@role_required("student")
def get_student_profile():

    email = session["email"]

    profile = student_profiles.get(email, {
        "name": "",
        "phone": "",
        "college": "",
        "degree": "",
        "skills": "",
        "location": ""
    })

    return jsonify({
        "success": True,
        "profile": profile
    }), 200


# STUDENT PROFILE - SAVE
@app.route("/api/student/profile", methods=["POST"])
@role_required("student")
def save_student_profile():

    email = session["email"]
    data = request.get_json(silent=True) or {}

    profile = {
        "name": data.get("name", "").strip(),
        "phone": data.get("phone", "").strip(),
        "college": data.get("college", "").strip(),
        "degree": data.get("degree", "").strip(),
        "skills": data.get("skills", "").strip(),
        "location": data.get("location", "").strip()
    }

    student_profiles[email] = profile

    return jsonify({
        "success": True,
        "message": "Profile saved successfully!"
    }), 200


# COMPANY APPLICATIONS API
@app.route("/api/company/applications", methods=["GET"])
@role_required("company")
def company_applications():

    return jsonify({
        "success": True,
        "applications": applications
    }), 200


# COMPANY - PUBLISH INTERNSHIP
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

    if not all([
        title, company, location, skills,
        duration, mode, description
    ]):
        return jsonify({
            "success": False,
            "message": "Please fill in all internship details."
        }), 400

    if mode not in ["Remote", "On-site", "Hybrid"]:
        return jsonify({
            "success": False,
            "message": "Please select a valid work mode."
        }), 400

    new_internship = {
        "id": max(
            (item["id"] for item in internships),
            default=0
        ) + 1,
        "title": title,
        "company": company,
        "location": location,
        "skills": skills,
        "duration": duration,
        "mode": mode,
        "description": description,
        "posted_by": session["email"]
    }

    internships.append(new_internship)

    return jsonify({
        "success": True,
        "message": "Internship published successfully!",
        "internship": new_internship
    }), 201


# STUDENT - VIEW PUBLISHED INTERNSHIPS
@app.route("/api/internships", methods=["GET"])
@role_required("student")
def get_published_internships():

    return jsonify({
        "success": True,
        "internships": internships
    }), 200


# ADMIN DASHBOARD API
@app.route("/api/admin/overview", methods=["GET"])
@role_required("admin")
def admin_overview():

    students = [
        {
            "name": "Amit",
            "email": "student@example.com"
        }
    ]

    companies = [
        {
            "name": "Demo Recruiter",
            "email": "recruiter@example.com"
        }
    ]

    return jsonify({
        "success": True,
        "students": students,
        "companies": companies,
        "internships": internships,
        "applications": applications
    }), 200


# RUN FLASK SERVER
if __name__ == "__main__":
    app.run(debug=True, port=5000)
