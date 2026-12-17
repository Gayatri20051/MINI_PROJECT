
const API_URL = window.location.origin === "null" ? "http://127.0.0.1:5000" : "";

// LOAD STUDENT APPLICATIONS
async function loadApplications() {
    try {
        const response = await fetch(`${API_URL}/api/applications`, {
            method: "GET",
            credentials: "include"
        });

        const data = await response.json();

        if (response.status === 401 || response.status === 403) {
            alert(data.message || "Please login as a student.");
            window.location.href = "/login.html";
            return;
        }

        if (data.success) {
            displayApplications(data.applications);
            updateStats(data.applications);
        } else {
            document.getElementById("applicationList").textContent =
                data.message || "Unable to load applications.";
        }

    } catch (error) {
        console.error("Applications error:", error);
        document.getElementById("applicationList").textContent =
            "Unable to load applications. Please start Flask.";
    }
}

// DISPLAY APPLICATIONS
function displayApplications(applications) {
    const list = document.getElementById("applicationList");
    list.innerHTML = "";

    if (applications.length === 0) {
        list.textContent = "No applications found.";
        return;
    }

    applications.forEach(app => {
        const card = document.createElement("div");
        card.className = "application-card";

        card.innerHTML = `
            <h3>${app.role}</h3>
            <p>Company: ${app.company}</p>
            <p>Location: ${app.location}</p>
            <span class="status">${app.status}</span>
        `;

        list.appendChild(card);
    });
}

// UPDATE APPLICATION STATISTICS
function updateStats(applications) {
    document.getElementById("total").textContent = applications.length;

    document.getElementById("pending").textContent =
        applications.filter(app => app.status === "Pending").length;

    document.getElementById("accepted").textContent =
        applications.filter(app => app.status === "Selected").length;

    document.getElementById("rejected").textContent =
        applications.filter(app => app.status === "Rejected").length;
}

// LOAD STUDENT PROFILE
async function loadProfile() {
    try {
        const response = await fetch(`${API_URL}/api/student/profile`, {
            method: "GET",
            credentials: "include"
        });

        const data = await response.json();

        if (!response.ok) {
            document.getElementById("profileMessage").textContent =
                data.message || "Unable to load profile.";
            return;
        }

        const profile = data.profile;

        document.getElementById("studentName").value = profile.name || "";
        document.getElementById("studentPhone").value = profile.phone || "";
        document.getElementById("college").value = profile.college || "";
        document.getElementById("degree").value = profile.degree || "";
        document.getElementById("skills").value = profile.skills || "";
        document.getElementById("location").value = profile.location || "";

        const userResponse = await fetch(`${API_URL}/api/me`, {
            credentials: "include"
        });

        const userData = await userResponse.json();

        if (userData.success) {
            document.getElementById("studentEmail").value = userData.email;
        }

    } catch (error) {
        console.error("Profile loading error:", error);
        document.getElementById("profileMessage").textContent =
            "Unable to connect to the server.";
    }
}

// SAVE STUDENT PROFILE
document.getElementById("profileForm").addEventListener("submit", async function(event) {
    event.preventDefault();

    const profileMessage = document.getElementById("profileMessage");

    const profile = {
        name: document.getElementById("studentName").value,
        phone: document.getElementById("studentPhone").value,
        college: document.getElementById("college").value,
        degree: document.getElementById("degree").value,
        skills: document.getElementById("skills").value,
        location: document.getElementById("location").value
    };

    profileMessage.textContent = "Saving profile...";

    try {
        const response = await fetch(`${API_URL}/api/student/profile`, {
            method: "POST",
            headers: {
                "Content-Type": "application/json"
            },
            credentials: "include",
            body: JSON.stringify(profile)
        });

        const data = await response.json();

        if (response.ok && data.success) {
            profileMessage.textContent = "Profile saved successfully!";
        } else {
            profileMessage.textContent =
                data.message || "Unable to save profile.";
        }

    } catch (error) {
        console.error("Profile saving error:", error);
        profileMessage.textContent =
            "Unable to connect to the server.";
    }
});

// SEARCH APPLICATIONS
document.getElementById("search").addEventListener("input", function() {
    const searchValue = this.value.toLowerCase();

    document.querySelectorAll(".application-card").forEach(card => {
        card.style.display =
            card.textContent.toLowerCase().includes(searchValue)
                ? "block"
                : "none";
    });
});

// STUDENT LOGOUT
async function logoutStudent() {
    try {
        const response = await fetch(`${API_URL}/api/logout`, {
            method: "POST",
            credentials: "include"
        });

        const data = await response.json();

        if (response.ok && data.success) {
            alert("Logged out successfully!");
            window.location.href = "/login.html";
        } else {
            alert(data.message || "Unable to logout.");
        }

    } catch (error) {
        console.error("Logout error:", error);
        alert("Unable to connect to the server.");
    }
}

// CONNECT LOGOUT BUTTON
document.getElementById("logoutBtn").addEventListener("click", logoutStudent);

// START STUDENT DASHBOARD
loadApplications();
loadProfile();
