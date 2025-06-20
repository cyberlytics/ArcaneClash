const backendURL = 'http://127.0.0.1:8000';

async function fetchUserData() {
    const userHeader = document.getElementById("username-header");
    const welcomeText = document.getElementById("welcome-text");
    const loginLink = document.getElementById("login-link");
  
    const token = localStorage.getItem("token");
    if (!token) {
        // no token 
        window.location.href = "./login.html";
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

        const userName = userData.username;
        // update header with username

        if (userHeader){
            // show welcome text
            userHeader.textContent = `Welcome , ${userName}!`;
            welcomeText.style.display ="inline";
            
            // fill table with user stats
        }
        } else {
            if (userHeader){
            userHeader.textContent = "Please sign in to view your account data";
            // show link to login page
            loginLink.style.display ="inline";
            }
        }
    } catch (err) {
        if (userHeader){
            userHeader.textContent = "Please sign in to view your account data";
            // show link to login page
            loginLink.style.display ="inline";
        }
    }
}
async function getMyData(){
    const response = await fetch("http://192.168.2.195:8000/getmydata", {
    method: "POST",
    headers: {
      "Content-Type": "application/json"
    },
    body: JSON.stringify({
      username: username,
    })
  });
   const user = await response.json();
}
fetchUserData();