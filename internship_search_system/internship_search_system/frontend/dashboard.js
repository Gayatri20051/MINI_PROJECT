
const API_URL = window.location.origin === "null" ? "http://127.0.0.1:5000" : "";

// CHECK LOGIN AND ROLE
async function checkAccess() {
    try {
        const response = await fetch(`${API_URL}/api/me`, {
            method: "GET",
            credentials: "include"
        });

        if (!response.ok) {
            alert("Please login first!");
            window.location.href = "/login.html";
            return false;
        }

        const data = await response.json();

        const requiredRole = document.body.dataset.role;

        if (data.role !== requiredRole) {
            alert("Access denied! You are not authorized.");
            window.location.href = "/login.html";
            return false;
        }

        return true;

    } catch (error) {
        console.error("Access check error:", error);
        alert("Unable to connect to server.");
        return false;
    }
}


// LOGOUT FUNCTION
async function logout() {
    try {
        await fetch(`${API_URL}/api/logout`, {
            method: "POST",
            credentials: "include"
        });

        alert("Logged out successfully!");
        window.location.href = "/login.html";

    } catch (error) {
        console.error("Logout error:", error);
        window.location.href = "/login.html";
    }
}


// SHOW INTERNSHIP FORM
function showInternshipForm() {
    const formSection = document.getElementById("postInternshipSection");

    if (formSection) {
        formSection.style.display = "block";
        formSection.scrollIntoView({
            behavior: "smooth"
        });
    }
}


// PUBLISH INTERNSHIP
async function publishInternship(event) {

    event.preventDefault();

    const message = document.getElementById("internshipMessage");
    const submitButton = document.querySelector(
        "#internshipForm button[type='submit']"
    );

    const internshipData = {
        title: document.getElementById("internshipTitle").value.trim(),
        company: document.getElementById("companyName").value.trim(),
        location: document.getElementById("internshipLocation").value.trim(),
        skills: document.getElementById("internshipSkills").value.trim(),
        duration: document.getElementById("internshipDuration").value.trim(),
        mode: document.getElementById("internshipMode").value,
        description: document.getElementById("internshipDescription").value.trim()
    };

    try {

        message.textContent = "Publishing internship...";
        message.style.color = "#243b67";

        submitButton.disabled = true;

        const response = await fetch(`${API_URL}/api/company/internships`, {
            method: "POST",
            headers: {
                "Content-Type": "application/json"
            },
            credentials: "include",
            body: JSON.stringify(internshipData)
        });

        const data = await response.json();

        if (!response.ok) {
            message.textContent = data.message || "Unable to publish internship.";
            message.style.color = "red";
            return;
        }

        message.textContent = "Internship published successfully!";
        message.style.color = "green";

        document.getElementById("internshipForm").reset();

        console.log("Published Internship:", data.internship);

    } catch (error) {

        console.error("Publish internship error:", error);

        message.textContent = "Server connection failed. Please try again.";
        message.style.color = "red";

    } finally {
        submitButton.disabled = false;
    }
}


// LOAD COMPANY APPLICATIONS
async function loadCompanyApplications() {
    try {
        const response = await fetch(`${API_URL}/api/company/applications`, {
            credentials: "include"
        });

        if (!response.ok) {
            throw new Error("Unable to load applications");
        }

        const data = await response.json();

        const container = document.getElementById("companyApplications");

        if (!container) return;

        const applications = data.applications || [];

        if (applications.length === 0) {
            container.innerHTML = "<p>No student applications available.</p>";
            return;
        }

        container.innerHTML = applications.map(app => `
            <div class="dashboard-card">
                <h3>${app.student || app.name || "Student"}</h3>
                <p><strong>Internship:</strong> ${app.internship || app.position || app.role || "Not specified"}</p>
                <p><strong>Company:</strong> ${app.company || "Not specified"}</p>
                <p><strong>Location:</strong> ${app.location || "Not specified"}</p>
                <p><strong>Status:</strong> <span id="status-${app.id}">${app.status || "Pending"}</span></p>
                <div style="display:flex; gap:8px; flex-wrap:wrap;">
                    <button type="button" onclick="updateAppStatus(${app.id}, 'Selected')">Accept</button>
                    <button type="button" onclick="updateAppStatus(${app.id}, 'Rejected')">Reject</button>
                    <button type="button" onclick="updateAppStatus(${app.id}, 'Pending')">Mark Pending</button>
                </div>
            </div>
        `).join("");

    } catch (error) {
        console.error("Company applications error:", error);

        const container = document.getElementById("companyApplications");

        if (container) {
            container.innerHTML = "<p>Unable to load applications.</p>";
        }
    }
}

// UPDATE APPLICATION STATUS (COMPANY)
async function updateAppStatus(applicationId, status) {
    try {
        const response = await fetch(`${API_URL}/api/company/applications/${applicationId}/status`, {
            method: "PUT",
            headers: {
                "Content-Type": "application/json"
            },
            credentials: "include",
            body: JSON.stringify({ status })
        });
        const data = await response.json();
        if (!response.ok) {
            alert(data.message || "Unable to update status.");
            return;
        }
        loadCompanyApplications();
    } catch (error) {
        console.error("Update status error:", error);
        alert("Unable to connect to server.");
    }
}


// LOAD ADMIN DASHBOARD
async function loadAdminOverview() {
    try {
        const response = await fetch(`${API_URL}/api/admin/overview`, {
            credentials: "include"
        });

        if (!response.ok) {
            throw new Error("Unable to load admin overview");
        }

        const data = await response.json();

        displayAdminData("adminStudents", data.students || [], "students");
        displayAdminData("adminCompanies", data.companies || [], "companies");
        displayAdminData("adminInternships", data.internships || [], "internships");
        displayAdminData("adminApplications", data.applications || [], "applications");

    } catch (error) {
        console.error("Admin dashboard error:", error);
    }
}


// DISPLAY ADMIN DATA
function displayAdminData(elementId, items, type) {
    const container = document.getElementById(elementId);

    if (!container) return;

    if (items.length === 0) {
        container.innerHTML = "<p>No records available.</p>";
        return;
    }

    container.innerHTML = items.map(item => {

        if (type === "students") {
            return `
                <div class="dashboard-card">
                    <h3>${item.name || "Student"}</h3>
                    <p>${item.email || ""}</p>
                </div>
            `;
        }

        if (type === "companies") {
            return `
                <div class="dashboard-card">
                    <h3>${item.name || "Company"}</h3>
                    <p>${item.email || ""}</p>
                </div>
            `;
        }

        if (type === "internships") {
            return `
                <div class="dashboard-card">
                    <h3>${item.title || "Internship"}</h3>
                    <p>${item.company || ""}</p>
                    <p>${item.location || ""}</p>
                </div>
            `;
        }

        if (type === "applications") {
            return `
                <div class="dashboard-card">
                    <h3>${item.student || item.name || "Student"}</h3>
                    <p>Internship: ${item.internship || item.position || item.role || ""}</p>
                    <p>Status: ${item.status || "Pending"}</p>
                </div>
            `;
        }

    }).join("");
}


// START DASHBOARD
document.addEventListener("DOMContentLoaded", async function () {

    const allowed = await checkAccess();

    if (!allowed) return;

    const role = document.body.dataset.role;

    if (role === "company") {

        loadCompanyApplications();

        const internshipForm = document.getElementById("internshipForm");

        if (internshipForm) {
            internshipForm.addEventListener("submit", publishInternship);
        }
    }

    if (role === "admin") {
        loadAdminOverview();
    }

});
