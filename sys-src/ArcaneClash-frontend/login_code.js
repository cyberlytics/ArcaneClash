import { clearUserLocalStorage } from "./auth.js";

const loginButton = document.getElementById("login_button");
const toggleButton = document.getElementById("toggle-button");
const backendURL = 'http://45.81.233.26:8000';

if (loginButton){
  loginButton.addEventListener('click', async () =>{
    await sendLogin();
  });
}
// Return the cleaned user input to avoid malicious XSS attacks if later inserted in HTML
function getSanitizedElementInput(elementId){
    const input = document.getElementById(elementId).value;
    if(!input){
        return '';
    }
    return DOMPurify.sanitize(input);
}
function showPopup(message){
    const popup = document.getElementById('server-feedback');
    if (!popup){
        return;
    }
    popup.textContent = message;
    popup.classList.remove('hidden');
    popup.classList.add('visible');
}
function hidePopup(){
    const popup = document.getElementById('server-feedback');
    if (!popup){
        return;
    }
    popup.classList.remove('visible');
    popup.classList.add('hidden');
}

 async function sendLogin(){
  // get remember_me value when login and not when script is loaded
  let createToken = document.getElementById("check_box").checked;
  console.log( document.getElementById("check_box").checked)

  // get sanitized values
  const usernameValue = getSanitizedElementInput("username_box");
  const passwordValue = getSanitizedElementInput("password");

  if (!usernameValue || !passwordValue){
    showPopup("Username or Password can not be empty");
    return;
  }
  try{
    const response = await fetch(`${backendURL}/login`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        username: usernameValue,
        password: passwordValue,
        remember_me: createToken
      })
    });

    if (!response.ok){
      const data = await response.json();
      showPopup(data.detail);
      return;
      
    }else{
        let data = await response.json();

        // clear local Storage before new login
        clearUserLocalStorage();

        localStorage.setItem("username", usernameValue);
        localStorage.setItem("access_token", data.access_token);
        window.location.href = "index.html";

        // if remember_me true
        if(data.refresh_token){
          localStorage.setItem("refresh_token", data.refresh_token);
        }
    }
    hidePopup();
  } catch (err) {
      showPopup("Server not available");
  }
}
function changeIcon(){
    const passwordInput = document.getElementById("password");
    const icon = document.getElementById("invisible");
    const icon2 = document.getElementById("visible");
    if (passwordInput.type === "password") {
        passwordInput.type = "text";
        icon.style.display = "none";
        icon2.style.display = "inline";
    } else {
        passwordInput.type = "password";
        icon2.style.display = "none";
        icon.style.display = "inline";
    }
}
if(toggleButton){
  toggleButton.addEventListener("click", () =>{
    changeIcon();
  });
}