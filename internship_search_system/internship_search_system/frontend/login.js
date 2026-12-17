
const API_URL = window.location.origin === "null" ? "http://127.0.0.1:5000" : "";
const loginForm = document.getElementById("loginForm");
const message = document.getElementById("message");

loginForm.addEventListener("submit", async function(event) {
    event.preventDefault();

    const role = document.getElementById("role").value;
    const email = document.getElementById("email").value;
    const password = document.getElementById("password").value;

    message.textContent = "Checking login details...";

    try {
        const response = await fetch(
            `${API_URL}/api/login`,
            {
                method: "POST",
                headers: {
                    "Content-Type": "application/json"
                },
                credentials: "include",
                body: JSON.stringify({
                    role: role,
                    email: email,
                    password: password
                })
            }
        );

        const data = await response.json();

        if (data.success) {
            message.textContent = "Login successful!";

            if (data.role === "student") {
                window.location.href = "/page3/index.html";
            }
            else if (data.role === "company") {
                window.location.href = "/company.html";
            }
            else if (data.role === "admin") {
                window.location.href = "/admin.html";
            }
        } else {
            message.textContent = data.message;
        }

    } catch (error) {
        console.error("Login error:", error);
        message.textContent =
            "Cannot connect to server. Please start Flask.";
    }
});
