const backendURL = 'http://127.0.0.1:8000';

async function fetchUserData() {
  // TODO Check if user is logged in --> display Login/Logout Nav
  const token = localStorage.getItem("token");
  console.log("Hello")
  if (!token) {
    // no token, redirect to login
    // window.location.href = "./login.html";
    return;
  }
  
  try {
    const response = await fetch(`${backendURL}/me`, {
      method: "GET",
      headers: {
        "Authorization": `Bearer ${token}`
      }
    });

    if (response.ok) {
      const userData = await response.json();
      console.log("User data:", userData);
      // Update the page with userData here
    } else {
      console.error("Failed to fetch user data");
      // Possibly redirect to login
    }
  } catch (err) {
    console.error("Network error", err);
  }
  
}