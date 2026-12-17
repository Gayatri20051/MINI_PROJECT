const API_URL = window.location.origin === "null" ? "http://127.0.0.1:5000" : "";

// ALL INTERNSHIPS LOADED FROM ENGINE 1 VIA FLASK
let internships = [];

// GET HTML ELEMENTS
const searchInput = document.getElementById("searchInput");
const userSkillsInput = document.getElementById("userSkillsInput");
const roleFilter = document.getElementById("roleFilter");
const locationFilter = document.getElementById("locationFilter");
const skillFilter = document.getElementById("skillFilter");
const modeFilter = document.getElementById("modeFilter");
const durationFilter = document.getElementById("durationFilter");
const strictFilter = document.getElementById("strictFilter");
const sortFilter = document.getElementById("sortFilter");

const internshipList = document.getElementById("internshipList");
const resultCount = document.getElementById("resultCount");
const noResults = document.getElementById("noResults");

const detailsModal = document.getElementById("detailsModal");
const modalDetails = document.getElementById("modalDetails");

function populateSelect(selectEl, defaultLabel, items) {
    const current = selectEl.value;
    selectEl.innerHTML = `<option value="">${defaultLabel}</option>`;
    items.forEach(item => {
        const opt = document.createElement("option");
        opt.value = item;
        opt.textContent = item;
        selectEl.appendChild(opt);
    });
    if (current && items.includes(current)) {
        selectEl.value = current;
    }
}

function formatStipend(stipend, currency) {
    if (stipend === null || stipend === undefined) return "Not disclosed";
    if (Number(stipend) === 0) return "Unpaid";
    const symbol = currency === "INR" || !currency ? "₹" : `${currency} `;
    return `${symbol}${Number(stipend).toLocaleString("en-IN")} / month`;
}

// PREFILL FROM URL (?keyword=...) AND LOGGED-IN STUDENT PROFILE
function applyInitialUrlParams() {
    const params = new URLSearchParams(window.location.search);
    const kw = params.get("keyword");
    if (kw) {
        searchInput.value = kw;
    }
}

async function prefillStudentProfile() {
    try {
        const response = await fetch(`${API_URL}/api/student/profile`, {
            method: "GET",
            credentials: "include"
        });
        if (!response.ok) return;
        const data = await response.json();
        const profile = data.profile || {};
        if (profile.skills && !userSkillsInput.value.trim()) {
            userSkillsInput.value = profile.skills;
        }
        if (profile.location && !locationFilter.value) {
            const matchOption = Array.from(locationFilter.options).find(
                opt => opt.value.toLowerCase() === profile.location.trim().toLowerCase()
            );
            if (matchOption) {
                locationFilter.value = matchOption.value;
            }
        }
    } catch (_err) {
        // Browsing anonymously is allowed
    }
}

// FETCH INTERNSHIPS FROM ENGINE 1 (VIA FLASK)
async function loadInternships() {
    try {
        const response = await fetch(`${API_URL}/api/internships`, {
            method: "GET",
            credentials: "include"
        });

        if (!response.ok) {
            throw new Error("Could not load internships from server.");
        }

        const data = await response.json();
        internships = data.internships || [];

        const filters = data.filters || {};
        populateSelect(roleFilter, "All Roles", filters.roles || []);
        populateSelect(locationFilter, "All Locations", filters.locations || []);
        populateSelect(skillFilter, "All Skills", filters.skills || []);

        await prefillStudentProfile();
        await searchInternships();
    } catch (error) {
        console.error("Internship loading error:", error);
        resultCount.textContent = "Error loading internships: " + error.message;
        noResults.hidden = false;
    }
}

// DISPLAY INTERNSHIP CARDS
function displayInternships(data, meta) {
    internshipList.innerHTML = "";

    const countText = data.length + (data.length === 1 ? " internship found" : " internships found");
    const dedupNote = meta && meta.duplicatesRemoved
        ? ` • ${meta.duplicatesRemoved} duplicate(s) removed by Engine 2`
        : "";
    resultCount.textContent = countText + dedupNote;

    noResults.hidden = data.length !== 0;

    data.forEach(internship => {
        const card = document.createElement("div");
        card.className = "internship-card";

        const durationDisplay = internship.durationText || (internship.duration ? `${internship.duration} Months` : "Flexible");
        const stipendDisplay = formatStipend(internship.stipend, internship.stipendCurrency);
        const deadlineDisplay = internship.deadline ? `Closes: ${internship.deadline}` : "Rolling deadline";
        const locationDisplay = internship.location || "Location unspecified";
        const modeDisplay = internship.mode || "Mode flexible";

        const scoreBadge = typeof internship.score === "number" && internship.score > 0
            ? `<span style="background:#dbeafe; color:#1d4ed8; font-weight:bold; padding:5px 10px; border-radius:20px; font-size:13px; white-space:nowrap; height:fit-content;">${internship.score}% Match</span>`
            : "";

        const partsSummary = Array.isArray(internship.parts) && internship.parts.length
            ? `<p style="font-size:12px; color:#64748b; margin:6px 0 10px;">Rank factors: ${internship.parts.map(p => `${p.name} ${Math.round(p.value * 100)}%`).join(" · ")}</p>`
            : "";

        card.innerHTML = `
            <div class="card-top">
                <div>
                    <h3>${internship.title || internship.role}</h3>
                    <p class="company">${internship.company}${internship.category ? ` • ${internship.category}` : ""}</p>
                </div>
                ${scoreBadge}
            </div>

            <div class="internship-info">
                <span>📍 ${locationDisplay}</span>
                <span>💼 ${modeDisplay}</span>
                <span>⏳ ${durationDisplay}</span>
                <span>📅 ${deadlineDisplay}</span>
            </div>

            <div class="tag-container">
                ${(internship.skills || []).map(skill => `<span class="tag">${skill}</span>`).join("")}
            </div>

            ${partsSummary}

            <p class="stipend">${stipendDisplay}</p>

            <button class="view-btn" data-id="${internship.id}">
                View Details
            </button>
        `;

        internshipList.appendChild(card);
    });
}

// SEARCH, FILTER & RANK USING ENGINE 2
async function searchInternships() {
    const userSkills = userSkillsInput.value
        .split(",")
        .map(s => s.trim())
        .filter(Boolean);

    if (skillFilter.value && !userSkills.some(s => s.toLowerCase() === skillFilter.value.toLowerCase())) {
        userSkills.push(skillFilter.value);
    }

    const query = {
        keyword: searchInput.value.trim(),
        role: roleFilter.value,
        skills: userSkills,
        skill: skillFilter.value,
        location: locationFilter.value,
        mode: modeFilter.value,
        duration: durationFilter.value ? Number(durationFilter.value) : 0,
        strict: strictFilter.checked,
        sort: sortFilter.value || "score"
    };

    // Primary path: run Engine 2 directly in browser if loaded
    if (window.Engine2 && typeof window.Engine2.evaluateAndRank === "function") {
        let filteredRecords = internships;
        // Always enforce explicit single-skill dropdown filter even when soft-ranking location/mode
        if (query.skill) {
            const targetSkill = query.skill.toLowerCase();
            filteredRecords = internships.filter(it =>
                (it.skills || []).some(s => s.toLowerCase() === targetSkill)
            );
        }
        const evaluated = window.Engine2.evaluateAndRank(filteredRecords, query);
        displayInternships(evaluated.results, evaluated);
        return;
    }

    // Backup path: ask Flask to execute Engine 2 server-side
    try {
        const response = await fetch(`${API_URL}/api/internships/search`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            credentials: "include",
            body: JSON.stringify(query)
        });
        const data = await response.json();
        displayInternships(data.internships || [], data);
    } catch (err) {
        console.error("Search error:", err);
        displayInternships([], {});
    }
}

// EVENT LISTENERS
document.getElementById("searchBtn").addEventListener("click", searchInternships);
searchInput.addEventListener("keydown", function (event) {
    if (event.key === "Enter") {
        searchInternships();
    }
});
document.getElementById("applyBtn").addEventListener("click", searchInternships);
sortFilter.addEventListener("change", searchInternships);
strictFilter.addEventListener("change", searchInternships);

// VIEW DETAILS MODAL
internshipList.addEventListener("click", function (event) {
    const button = event.target.closest(".view-btn");
    if (!button) return;

    const id = button.dataset.id;
    const internship = internships.find(item => String(item.id) === String(id));
    if (!internship) return;

    const stipendDisplay = formatStipend(internship.stipend, internship.stipendCurrency);
    const durationDisplay = internship.durationText || (internship.duration ? `${internship.duration} Months` : "Flexible");
    const deadlineDisplay = internship.deadline || "Rolling / Not specified";

    const externalLinkHtml = internship.url
        ? `<p><strong>Official Posting:</strong> <a href="${internship.url}" target="_blank" rel="noopener noreferrer">${internship.url}</a></p>`
        : "";

    modalDetails.innerHTML = `
        <h2>${internship.title || internship.role}</h2>

        <p><strong>Company:</strong> ${internship.company}</p>
        <p><strong>Category:</strong> ${internship.category || "General"}</p>
        <p><strong>Location:</strong> ${internship.location || "Unspecified"}</p>
        <p><strong>Work Mode:</strong> ${internship.mode || "Flexible"}</p>
        <p><strong>Duration:</strong> ${durationDisplay}</p>
        <p><strong>Stipend:</strong> ${stipendDisplay}</p>
        <p><strong>Deadline:</strong> ${deadlineDisplay}</p>
        <p><strong>Source:</strong> ${internship.sourceName || "Internal Portal"}</p>
        <p><strong>Skills:</strong> ${(internship.skills || []).join(", ") || "Not specified"}</p>
        ${externalLinkHtml}

        <p><strong>Description:</strong><br>
        ${internship.description}</p>

        <button id="applyNowBtn" class="view-btn" data-id="${internship.id}">
            Apply Now
        </button>

        <p id="applyMessage"></p>
    `;

    detailsModal.hidden = false;
});

// APPLY NOW - SEND APPLICATION TO FLASK
modalDetails.addEventListener("click", async function (event) {
    const button = event.target.closest("#applyNowBtn");
    if (!button) return;

    const id = button.dataset.id;
    const internship = internships.find(item => String(item.id) === String(id));
    if (!internship) return;

    const message = document.getElementById("applyMessage");
    button.disabled = true;
    button.textContent = "Submitting...";

    try {
        const response = await fetch(`${API_URL}/api/applications`, {
            method: "POST",
            credentials: "include",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                internship_id: String(internship.id),
                role: internship.title || internship.role,
                company: internship.company,
                location: internship.location || "Remote"
            })
        });

        const data = await response.json();

        if (response.status === 401 || response.status === 403) {
            message.innerHTML = `Please <a href="/login.html" style="color:#2563eb; font-weight:bold;">login as a student</a> to apply.`;
            message.style.color = "red";
            button.disabled = false;
            button.textContent = "Apply Now";
            return;
        }

        if (!response.ok) {
            throw new Error(data.message || "Application failed.");
        }

        message.textContent = data.message;
        message.style.color = "green";
        button.textContent = "Applied Successfully";
    } catch (error) {
        message.textContent = error.message;
        message.style.color = "red";
        button.disabled = false;
        button.textContent = "Apply Now";
    }
});

// CLOSE MODAL
document.getElementById("closeModal").addEventListener("click", function () {
    detailsModal.hidden = true;
});
detailsModal.addEventListener("click", function (event) {
    if (event.target === detailsModal) {
        detailsModal.hidden = true;
    }
});

// RESET FILTERS
document.getElementById("resetBtn").addEventListener("click", function () {
    searchInput.value = "";
    userSkillsInput.value = "";
    roleFilter.value = "";
    locationFilter.value = "";
    skillFilter.value = "";
    modeFilter.value = "";
    durationFilter.value = "";
    strictFilter.checked = true;
    sortFilter.value = "score";
    searchInternships();
});

// INITIALIZE PAGE
applyInitialUrlParams();
loadInternships();
