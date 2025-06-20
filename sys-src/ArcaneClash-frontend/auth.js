const backendURL = 'http://127.0.0.1:8000';

export async function checkIfUserLoggedIn() {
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

export function getUsername() {
    const username = localStorage.getItem("username");
    if (username) {
        // Return username
        return username;
    }
    return ""; // Return empty string if there is no username saved
}