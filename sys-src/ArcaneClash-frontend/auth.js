import { jwtDecode } from 'https://esm.run/jwt-decode';
const backendURL = 'http://45.81.233.26:8000';

// This function ensures that the user has or requests a valid access token 
export async function checkIfUserHasValidToken() {
  const accessToken = localStorage.getItem("access_token");
  const refreshToken = localStorage.getItem("refresh_token");
  if (!accessToken && !refreshToken) {
    // User not logged in
    return false;
  }
  // Check if access token is still valid
  if (accessToken) {
    try {
        const response = await fetch(`${backendURL}/me`, {
        method: "GET",
        headers: {
            "Authorization": `Bearer ${accessToken}`
        }
        });

        if (response.ok) {
            // Valid
            const userData = await response.json();
            localStorage.setItem("username", userData.username);
            return true;
        } else {
            if (refreshToken){ // Check if refresh token can generate new access token
                return await generateNewAccessToken(refreshToken);
            }
            return false; // User not logged in
        }
    } catch (err) {
        console.log("Network Error", err);
        return false; // Default at error: User not logged in
    }
  }
  // No access token
  return false; // User not logged in
}

// Check if refresh token can generate a new access token
async function generateNewAccessToken(refreshToken){
    try {
        const response = await fetch(`${backendURL}/refresh_access_token`, {
        method: "POST",
        headers: {
            "Authorization": `Bearer ${refreshToken}`
        }
        });

        if (response.ok) {
            // Valid (new access token generated and put into local storage)
            const token = await response.json();
            localStorage.setItem("access_token", token.access_token);
            return true;
        } else {
            return false; // Refresh token not valid
        }
    } catch (err) {
        console.log("Network Error", err);
        return false; // Default at error: Not valid
    }
}

// This function doesn't ensure that the user has a valid token, but reduces server load
// By not calling the backend/me route with every refresh but still giving a more than good estimate
// The Account Page, which does need a valid access token uses checkIfUserHasValidToken()    
export function isUserLoggedIn(){
    const username = localStorage.getItem("username");
    const accessToken = localStorage.getItem("access_token");

    if(!username || !accessToken){
        return false; // No user is logged in
    }

    // Consider user logged in if he has a non expired access token or a non expired refresh token
    // Signature still could be invalid or tempered with, but that backend still catches that once user
    // wants to look at their account page
    if(!hasTokenExpired(accessToken)){
        return true;
    } 
    else{
        const refreshToken = localStorage.getItem("refresh_token");
        if(refreshToken && !hasTokenExpired(refreshToken)){
            return true;
        }
        return false
    }
}

// Not checking if signature is valid, just if token expiry timestamp wasn't reached yet
function hasTokenExpired(token){
    try {
      const tokenPayload = jwtDecode(token);
      const tokenExpiresAt = (tokenPayload.exp) * 1000; // Save as milliseconds
      // Check if token expiry is in the future or has already happened
      if ((tokenExpiresAt > Date.now())){
        return false;
      }
      return true;

    } catch (e) {
      console.error("Invalid JWT:", e);
      return true;
    }
}

// Clears token(s) and user specific elements from local Storage
export function clearUserLocalStorage(){
    localStorage.removeItem("access_token");
    localStorage.removeItem("refresh_token");
    localStorage.removeItem("username");
    localStorage.removeItem("cacheUserData");
    localStorage.removeItem("userDataTimestamp");
    localStorage.removeItem("accountAgeInDays");
    localStorage.removeItem("accountAgeTimestamp");
}

export function getUsername() {
    const username = localStorage.getItem("username");
    if (username) {
        // Return username
        return username;
    }
    return ""; // Return empty string if there is no username saved
}