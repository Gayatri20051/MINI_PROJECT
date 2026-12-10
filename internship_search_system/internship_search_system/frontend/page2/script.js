
const API_URL = "http://127.0.0.1:5000";

// SAMPLE INTERNSHIP DATA
const sampleInternships = [
    {
        id: 1,
        role: "Frontend Developer",
        company: "Tech Solutions",
        location: "Bengaluru",
        skills: ["HTML", "CSS", "JavaScript", "React"],
        mode: "Remote",
        duration: 3,
        durationText: "3 Months",
        stipend: 12000,
        description: "Work on responsive websites and develop user-friendly frontend interfaces."
    },
    {
        id: 2,
        role: "Java Developer",
        company: "Infosys",
        location: "Pune",
        skills: ["Java", "SQL"],
        mode: "On-site",
        duration: 6,
        durationText: "6 Months",
        stipend: 15000,
        description: "Learn Java programming and work on backend application development."
    },
    {
        id: 3,
        role: "Python Developer",
        company: "CodeCraft",
        location: "Hyderabad",
        skills: ["Python", "SQL"],
        mode: "Hybrid",
        duration: 3,
        durationText: "3 Months",
        stipend: 10000,
        description: "Develop Python applications and work with databases."
    },
    {
        id: 4,
        role: "Web Developer",
        company: "Digital World",
        location: "Mumbai",
        skills: ["HTML", "CSS", "JavaScript"],
        mode: "On-site",
        duration: 2,
        durationText: "2 Months",
        stipend: 8000,
        description: "Build and maintain websites using modern web technologies."
    },
    {
        id: 5,
        role: "Data Analyst",
        company: "DataTech",
        location: "Delhi",
        skills: ["Python", "SQL"],
        mode: "Remote",
        duration: 6,
        durationText: "6 Months",
        stipend: 18000,
        description: "Analyze datasets, prepare reports and identify useful business insights."
    },
    {
        id: 6,
        role: "UI/UX Designer",
        company: "Creative Studio",
        location: "Bengaluru",
        skills: ["HTML", "CSS"],
        mode: "Hybrid",
        duration: 1,
        durationText: "1 Month",
        stipend: 7000,
        description: "Design attractive interfaces and improve the user experience."
    }
];

// ALL INTERNSHIPS
let internships = [...sampleInternships];

// GET HTML ELEMENTS
const searchInput = document.getElementById("searchInput");
const roleFilter = document.getElementById("roleFilter");
const locationFilter = document.getElementById("locationFilter");
const skillFilter = document.getElementById("skillFilter");
const modeFilter = document.getElementById("modeFilter");
const durationFilter = document.getElementById("durationFilter");
const sortFilter = document.getElementById("sortFilter");

const internshipList = document.getElementById("internshipList");
const resultCount = document.getElementById("resultCount");
const noResults = document.getElementById("noResults");

const detailsModal = document.getElementById("detailsModal");
const modalDetails = document.getElementById("modalDetails");

// FETCH INTERNSHIPS FROM FLASK
async function loadInternships() {
    try {
        const response = await fetch(`${API_URL}/api/internships`, {
            method: "GET",
            credentials: "include"
        });

        if (!response.ok) {
            throw new Error("Could not load internships. Please login again.");
        }

        const data = await response.json();

        const companyInternships = (data.internships || []).map(item => {
            const durationText = String(item.duration || "");
            const durationNumber = parseInt(durationText, 10);

            return {
                id: `company-${item.id}`,
                role: item.title,
                company: item.company,
                location: item.location,
                skills: Array.isArray(item.skills)
                    ? item.skills
                    : String(item.skills || "")
                        .split(",")
                        .map(skill => skill.trim())
                        .filter(Boolean),
                mode: item.mode,
                duration: Number.isNaN(durationNumber) ? 0 : durationNumber,
                durationText: durationText,
                stipend: null,
                description: item.description || "No description provided."
            };
        });

        internships = [...sampleInternships, ...companyInternships];

        searchInternships();

    } catch (error) {
        console.error("Internship loading error:", error);

        internships = [...sampleInternships];
        searchInternships();

        resultCount.textContent =
            "Showing sample internships. " + error.message;
    }
}

// DISPLAY INTERNSHIP CARDS
function displayInternships(data) {

    internshipList.innerHTML = "";

    resultCount.textContent =
        data.length + (data.length === 1
            ? " internship found"
            : " internships found");

    noResults.hidden = data.length !== 0;

    data.forEach(internship => {

        const card = document.createElement("div");
        card.className = "internship-card";

        const durationDisplay =
            internship.durationText || `${internship.duration} Months`;

        const stipendDisplay =
            internship.stipend === null
                ? "Not specified"
                : `₹${internship.stipend.toLocaleString("en-IN")} / month`;

        card.innerHTML = `
            <div class="card-top">
                <div>
                    <h3>${internship.role}</h3>
                    <p class="company">${internship.company}</p>
                </div>
            </div>

            <div class="internship-info">
                <span>📍 ${internship.location}</span>
                <span>💼 ${internship.mode}</span>
                <span>⏳ ${durationDisplay}</span>
            </div>

            <div class="tag-container">
                ${internship.skills.map(skill =>
                    `<span class="tag">${skill}</span>`
                ).join("")}
            </div>

            <p class="stipend">${stipendDisplay}</p>

            <button class="view-btn" data-id="${internship.id}">
                View Details
            </button>
        `;

        internshipList.appendChild(card);
    });
}

// SEARCH AND FILTER FUNCTION
function searchInternships() {

    const keyword = searchInput.value.trim().toLowerCase();
    const role = roleFilter.value;
    const location = locationFilter.value;
    const skill = skillFilter.value;
    const mode = modeFilter.value;
    const duration = durationFilter.value;

    let filtered = internships.filter(internship => {

        const searchText = [
            internship.role,
            internship.company,
            internship.location,
            internship.description,
            ...internship.skills
        ].join(" ").toLowerCase();

        const matchesKeyword = searchText.includes(keyword);
        const matchesRole = !role || internship.role === role;
        const matchesLocation = !location || internship.location === location;
        const matchesSkill = !skill || internship.skills.includes(skill);
        const matchesMode = !mode || internship.mode === mode;

        const matchesDuration =
            !duration || internship.duration === Number(duration);

        return matchesKeyword &&
            matchesRole &&
            matchesLocation &&
            matchesSkill &&
            matchesMode &&
            matchesDuration;
    });

    // SORTING
    if (sortFilter.value === "stipend") {
        filtered.sort((a, b) =>
            (b.stipend || 0) - (a.stipend || 0)
        );
    }

    if (sortFilter.value === "duration") {
        filtered.sort((a, b) => a.duration - b.duration);
    }

    displayInternships(filtered);
}

// SEARCH BUTTON
document.getElementById("searchBtn")
    .addEventListener("click", searchInternships);

// ENTER KEY SEARCH
searchInput.addEventListener("keydown", function(event) {
    if (event.key === "Enter") {
        searchInternships();
    }
});

// APPLY FILTERS
document.getElementById("applyBtn")
    .addEventListener("click", searchInternships);

// SORTING
sortFilter.addEventListener("change", searchInternships);

// VIEW DETAILS
internshipList.addEventListener("click", function(event) {

    const button = event.target.closest(".view-btn");

    if (!button) return;

    const id = button.dataset.id;

    const internship = internships.find(
        item => String(item.id) === id
    );

    if (!internship) return;

    const stipendDisplay =
        internship.stipend === null
            ? "Not specified"
            : `₹${internship.stipend.toLocaleString("en-IN")} / month`;

    const durationDisplay =
        internship.durationText || `${internship.duration} Months`;

    modalDetails.innerHTML = `
        <h2>${internship.role}</h2>

        <p><strong>Company:</strong> ${internship.company}</p>
        <p><strong>Location:</strong> ${internship.location}</p>
        <p><strong>Work Mode:</strong> ${internship.mode}</p>
        <p><strong>Duration:</strong> ${durationDisplay}</p>
        <p><strong>Stipend:</strong> ${stipendDisplay}</p>
        <p><strong>Required Skills:</strong> ${internship.skills.join(", ")}</p>

        <p><strong>Description:</strong><br>
        ${internship.description}</p>

        <button id="applyNowBtn" class="view-btn"
            data-id="${internship.id}">
            Apply Now
        </button>

        <p id="applyMessage"></p>
    `;

    detailsModal.hidden = false;
});

// APPLY NOW - SEND APPLICATION TO FLASK
modalDetails.addEventListener("click", async function(event) {

    const button = event.target.closest("#applyNowBtn");

    if (!button) return;

    const id = button.dataset.id;

    const internship = internships.find(
        item => String(item.id) === id
    );

    if (!internship) return;

    const message = document.getElementById("applyMessage");

    button.disabled = true;
    button.textContent = "Submitting...";

    try {

        const response = await fetch(`${API_URL}/api/applications`, {
            method: "POST",
            credentials: "include",
            headers: {
                "Content-Type": "application/json"
            },
            body: JSON.stringify({
                internship_id: internship.id,
                role: internship.role,
                company: internship.company,
                location: internship.location
            })
        });

        const data = await response.json();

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
document.getElementById("closeModal")
    .addEventListener("click", function() {
        detailsModal.hidden = true;
    });

// CLOSE MODAL OUTSIDE CLICK
detailsModal.addEventListener("click", function(event) {
    if (event.target === detailsModal) {
        detailsModal.hidden = true;
    }
});

// RESET FILTERS
document.getElementById("resetBtn")
    .addEventListener("click", function() {

        searchInput.value = "";
        roleFilter.value = "";
        locationFilter.value = "";
        skillFilter.value = "";
        modeFilter.value = "";
        durationFilter.value = "";
        sortFilter.value = "default";

        searchInternships();
    });

// LOAD INTERNSHIPS WHEN PAGE OPENS
loadInternships();
