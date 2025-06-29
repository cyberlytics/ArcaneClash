import { checkIfUserHasValidToken, getUsername , isUserLoggedIn} from './auth.js'
const backendURL = 'http://45.81.233.26:8000';

async function setWelcomeHeaderAndFillStats() {
    const userHeader = document.getElementById("username-header");
    const welcomeText = document.getElementById("welcome-text");
    const loginLink = document.getElementById("login-link");

    let success = false;

    // check if user is logged in with estimated function to reduce server load
    const checkEstimateUserIsLoggedIn = isUserLoggedIn();

    // check data in cache and timestamp of data
    const statsInCache = checkDataInCache();
    const accountAgeInCache = checkAccountAgeCache();

    // user is logged in and data is valid in Local Storage
    if (checkEstimateUserIsLoggedIn && statsInCache && accountAgeInCache){
        // show welcome text
        const userName = getUsername();
        userHeader.textContent = `Welcome, ${userName}!`;
        welcomeText.style.opacity = "1";

        // get stats and account age from Local Storage and fill lists
        getStatsFromCache();
        getAccountAgeFromCache();
        success = true;

    } else {
        const userLoggedIn = await checkIfUserHasValidToken();

        if (userLoggedIn){
            // show welcome text
            const userName = getUsername();
            userHeader.textContent = `Welcome , ${userName}!`;
            welcomeText.style.opacity = "1";

            const receivedStats = await getStats();
            const receivedAge = await getAccountAge();

            if (receivedStats && receivedAge){
                // get stats and account age from Local Storage and fill lists
                getStatsFromCache();
                getAccountAgeFromCache();
                success = true;
            }
        }
    }
    if (!success){
        // user is not logged in 
        userHeader.textContent = "Please sign in to view your account data";
        // show link to login page
        loginLink.style.display ="inline"; 
    }      
}

async function getStats(){
    const accessToken = localStorage.getItem("access_token");
    const response = await fetch(`${backendURL}/user_stats`, {
        method: "GET",
        headers: {
            "Authorization": `Bearer ${accessToken}`
        }
    });

    if (!response.ok){
        return false;
    } 
    const userData = await response.json();

    if (userData){
        const kills = userData.kills;
        const deaths = userData.deaths;
        const wins = userData.wins;
        const playtime = userData.playtime_mins;
        const lastPlayedAt = userData.last_played_at;
        let ratio;

        // K/D ratio
        if (deaths == 0){
            ratio = kills;
        } else {
            ratio = kills/deaths;
            ratio = ratio.toFixed(2);
        }
        // store users stats in LocalStorage to reduce backend load

        const cacheUserData = [kills, deaths, wins, playtime, ratio, lastPlayedAt];
        // save data array as string
        localStorage.setItem("cacheUserData", JSON.stringify(cacheUserData));
        // save current timestamp 
        localStorage.setItem("userDataTimestamp", Date.now()); 
        return true;

    } else {
        return false;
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
        return false;
    }
    // cache is valid
    return true;
}

function getStatsFromCache(){
    // check if values are in LocalStorage
    const cacheJSON = localStorage.getItem("cacheUserData");
    if (cacheJSON){
        const dataArray = JSON.parse(cacheJSON);
        if(!dataArray){
            return;
        }
        const kills = dataArray[0];
        const deaths = dataArray[1];
        const wins = dataArray[2];
        const playtime = dataArray[3];
        const ratio = dataArray[4];
        const lastPlayedAt = dataArray[5];

        fillList(kills, deaths, wins, playtime, ratio, lastPlayedAt);
    } 
}

function fillList(kills, deaths, wins, playtime, ratio, lastPlayedAt){
    let space = " ";
    document.getElementById("kills-value").textContent = space + kills;
    document.getElementById("deaths-value").textContent = space + deaths;
    document.getElementById("wins-value").textContent = space + wins;
    
    let playtimeStr = "";
    if (playtime > 60){
      playtimeStr = `${(Math.floor(playtime / 60))} h ${(Math.floor(playtime % 60))} min`;
    }
    else{
      playtimeStr = `${(playtime)} min`;
    }
    document.getElementById("playtime-value").textContent = space + playtimeStr;
    document.getElementById("kd-value").textContent = space + ratio;
    document.getElementById("last-played-at-value").textContent = space + lastPlayedAt;
    // show list
    document.getElementById("userdata").style.display = "block";
}

async function getAccountAge(){

    const accessToken = localStorage.getItem("access_token");
    const response = await fetch(`${backendURL}/account_age`, {
        method: "GET",
        headers: {
            "Authorization": `Bearer ${accessToken}`
        }
    });

    if (!response.ok){
        return false;
    }
    const dataAccountAge = await response.json();

    if (dataAccountAge){
        const accountAgeInDays = dataAccountAge["Account Age in Days"];
        // store account age in LocalStorage to reduce backend load
        // save data array as string
        localStorage.setItem("accountAgeInDays", JSON.stringify(accountAgeInDays));
        // save current timestamp 
        localStorage.setItem("accountAgeTimestamp", Date.now());  
        return true;

    } else {
        return false;
    }
}

function checkAccountAgeCache(){
     // check if values are in LocalStorage
    const cacheJSON = localStorage.getItem("accountAgeInDays");
    if (!cacheJSON){
        return false;
    }
    // check if timestamp is older than 5 minutes
    const maxTime = 5 * 60 * 1000;
    const timestamp = Number(localStorage.getItem("accountAgeTimestamp"));
    if ((Date.now() - timestamp) > maxTime){
        return false;
    }
    // cache is valid
    return true;
}

function getAccountAgeFromCache(){
    // check if values are in LocalStorage
    const cacheJSON = localStorage.getItem("accountAgeInDays");
    if (cacheJSON){
        const accountAgeInDays = JSON.parse(cacheJSON);
        if(!accountAgeInDays){
            return;
        }
        fillAccountAge(accountAgeInDays);
    }
}
function fillAccountAge(accountAgeInDays){

    const accountAge = document.getElementById("account-age");
    const space = " ";
    // display account age in years
    if (accountAgeInDays > 365){
        const years = Math.floor(accountAgeInDays/365);
        const days = accountAgeInDays - (years * 365);
        if (years == 1){
            accountAge.textContent = space + years + space +  "Year and" + space + days + space + "Days"
        } else {
            accountAge.textContent = space + years + space + "Years and" + space + days + space + "Days"
        }    
    // display account age in days
    } else {
        if (accountAgeInDays == 1){
            accountAge.textContent = space + accountAgeInDays + space + "Day"
        } else {
            accountAge.textContent = space + accountAgeInDays + space + "Days"
        }
    }
    // show 
    document.getElementById("account-info").style.display = "block";
}

document.addEventListener("DOMContentLoaded", async function () {
    await setWelcomeHeaderAndFillStats();
});