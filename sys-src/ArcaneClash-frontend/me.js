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
async function getMyData(username){
    const response = await fetch(`${backendURL}/user_stats`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json"
    },
    body: JSON.stringify({
      username: username,
    })
  });

  if (response.ok) {
    const userData = await response.json();

    if (userData){
        const kills = userData.kills;
        const deaths = userData.deaths;
        const wins = userData.wins;
        const playtime = userData.playtime_mins;
        let ratio;
        
        // K/D ratio
        if (deaths == 0){
            ratio = kills;
        } else {
            ratio = kills/deaths;
            ratio = ratio.toFixed(2);
        }
        // store users tats in LocalStorage to reduce backend load

        const cacheUserData = [kills, deaths, wins, playtime, ratio];
        // save data array as string
        localStorage.setItem("cacheUserData", JSON.stringify(cacheUserData));
        // save current timestamp 
        localStorage.setItem("userDataTimestamp", Date.now());  
    }
  }
}

function checkDataInCache(){
    // check if values are in LocalStorage
    const cacheJSON = localStorage.getItem("cacheUserData");

    if (!cacheJSON){
        return false;
    }
    // check if timestamp is older than 5 minutes
    const maxTime = 5 * 60 * 1000;
    const timestamp = Number(localStorage.getItem("userDataTimestamp"));
    if ((Date.now() - timestamp) > maxTime){
        return false
    }
    // cache is valid
    return true
}

function getDataFromCache(){
    // check if values are in LocalStorage
    const cacheJSON = localStorage.getItem("cacheUserData");
    if (cacheJSON){
        const dataArray = JSON.parse(cacheJSON);
        if(!dataArray){
            return
        }
        const kills = dataArray[0];
        const deaths = dataArray[1];
        const wins = dataArray[2];
        const playtime = dataArray[3];
        const ratio = dataArray[4];

        fillList(kills, deaths, wins, playtime, ratio);
    } 
}

function fillList(kills, deaths, wins, playtime, ratio){
    let space = " ";
    document.getElementById("kills-value").textContent = space + kills;
    document.getElementById("deaths-value").textContent = space + deaths;
    document.getElementById("wins-value").textContent = space + wins;
    document.getElementById("playtime-value").textContent = space + playtime;
    document.getElementById("kd-value").textContent = space + ratio;
    // show list
}


fetchUserData();