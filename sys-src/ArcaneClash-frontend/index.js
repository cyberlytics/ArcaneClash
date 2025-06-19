const backendURL = 'http://127.0.0.1:8000';
const bestPlayersCacheUpdateInterval = 10 * 60 * 1000; // 10 Minutes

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

function cacheBestPlayersList(bestPlayers){
  // Save JSON as string
  localStorage.setItem("bestPlayers", JSON.stringify(bestPlayers));
  // Save current timestamp 
  localStorage.setItem("bestPlayersUpdatedAt", Date.now());
}

function checkIfBestPlayersListCached(){
  const bestPlayers = localStorage.getItem("bestPlayers");
  // Check if there is a list in cache
  if (!bestPlayers) {
    return false;
  }

  const bestPlayersUpdatedAt = Number(localStorage.getItem("bestPlayersUpdatedAt"));
  // Check if there is an update time in cache
  if (!bestPlayersUpdatedAt) {
    return false;
  }

  // Check if interval time has passed since cache has last been updated
  if ((Date.now() - bestPlayersUpdatedAt) > bestPlayersCacheUpdateInterval){
    return false;
  }

  // List is in Cache and still valid
  return true;
}

async function createBestPlayerTable(){
  const table = document.getElementsByClassName("description")[0];
  // Check if there is data in cache
  let data;
  if (checkIfBestPlayersListCached()){
    data = localStorage.getItem("bestPlayers");
    // Turn back into JSON format
    data = JSON.parse(data);
  }
  else{
    const response = await fetch(`${backendURL}/best_players`, {
      method: "GET",
    });
    data = await response.json();
    // Update cache with new data
    cacheBestPlayersList(data);
  }

  // Best players list is sorted, so user at the top is the top player
  let rank = 1;
  for (const [username, stats] of Object.entries(data)) {
    // Create cells
    const row = document.createElement("tr");
    const rankcell = document.createElement("td");
    const usercell = document.createElement("td");
    const wincell = document.createElement("td");
    const killcell = document.createElement("td");
    const deathcell = document.createElement("td");
    const kdcell = document.createElement("td");
    const playtimecell = document.createElement("td");
    // Assign cells with value
    killcell.id = "killcell";
    rankcell.textContent = rank;
    usercell.textContent = username;
    wincell.textContent = stats.wins;
    killcell.textContent = stats.kills;
    deathcell.textContent = stats.deaths;
    kdcell.textContent = stats.kd_ratio;
    // Format Playtime
    let playtime = "";
    if (stats.playtime_mins > 60){
      playtime = `${(Math.floor(stats.playtime_mins / 60))} h ${(Math.floor(stats.playtime_mins % 60))} min`;
    }
    else{
      playtime = `${(stats.playtime_mins)} min`;
    }
    playtimecell.textContent = playtime;

    // Add cells to table
    row.appendChild(rankcell);
    row.appendChild(usercell);
    row.appendChild(wincell);
    row.appendChild(killcell);
    row.appendChild(deathcell);
    row.appendChild(kdcell);
    row.appendChild(playtimecell)
    table.appendChild(row);
    // Increment rank by one for every user
    rank++;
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
  createBestPlayerTable();
  fetchUserData();
});
