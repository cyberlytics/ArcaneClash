const {createElement} = require("react");
  

async function fetchUserData() {
  const token = localStorage.getItem("token");
  console.log(token)
  if (!token) {
    // no token, redirect to login
    window.location.href = "/login.html";
    return;
  }
  
  try {
    const response = await fetch("http://localhost:8000/me", {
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

// Call it when page loads
fetchUserData();

async function createTable(){
  const table = document.getElementsByClassName("description")[0];
  console.log(table);
  const response = await fetch("http://localhost:8000/getalldata", {
    method: "GET",
  }
  );
  const data = await response.json()
  for(const user of data){
  console.log(user);
  }
  for(const user of data){
    const row = document.createElement("tr");
    const usercell = document.createElement("td");
    const killcell = document.createElement("td");
    killcell.id = "killcell";
    usercell.textContent = user.username;
    killcell.textContent = user.kills;
    row.appendChild(usercell);
    row.appendChild(killcell);
    table.appendChild(row);

  }
}
document.addEventListener("DOMContentLoaded", function () {
    createTable();
  });