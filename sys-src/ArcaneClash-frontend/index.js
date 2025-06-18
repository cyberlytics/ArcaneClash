const {createElement} = require("react");

async function fetchUserData() {
  const token = localStorage.getItem("token");
  console.log("Hello")
  if (!token) {
    // no token, redirect to login
    window.location.href = "/login.html";
    return;
  }
  
  try {
    const response = await fetch("http://192.168.2.195:8000/me", {
      method: "GET",
      headers: {
        "Authorization": `Bearer ${token}`
      }
    });

    if (response.ok) {
      const userData = await response.json();
      console.log("User data:", userData);
      createTable2(userData.username);
      // Update the page with userData here
    } else {
      console.error("Failed to fetch user data");
      // Possibly redirect to login
    }
  } catch (err) {
    console.error("Network error", err);
  }
  
}

async function createTable(){
  const table = document.getElementsByClassName("description")[0];
  console.log(table);
  const response = await fetch("http://192.168.2.195:8000/getalldata", {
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
  fetchUserData();
}
async function createTable2(username = "") {
    const table = document.getElementsByClassName("player-table")[0];
    const response = await fetch("http://192.168.2.195:8000/getmydata", {
    method: "POST",
    headers: {
      "Content-Type": "application/json"
    },
    body: JSON.stringify({
      username: username,
    })
  });
  const user = await response.json()
  console.log(user);
  const row = document.createElement("tr");
  const usercell = document.createElement("td");
  const killcell = document.createElement("td");
  const deathscell = document.createElement("td");
  const playedcell = document.createElement("td");
  killcell.id = "killcell";
  usercell.textContent = user.username;
  killcell.textContent = user.kills;
  deathscell.textContent = user.deaths;
  playedcell.textContent = user.played;
  row.appendChild(usercell);
  row.appendChild(killcell);
  row.appendChild(deathscell);
  row.appendChild(playedcell);
  table.appendChild(row);
}
document.addEventListener("DOMContentLoaded", function () {
  createTable();
  fetchUserData();
});
