const inputPassword = document.getElementById('password');
const inputPasswordRepeated = document.getElementById('repeated-password');
const inputUsername = document.getElementById('username');
const lockIcon = document.getElementById('lock-icon');
const lockIconRepeated = document.getElementById('lock-icon-repeated');
const usernameIcon = document.getElementById('username-icon');
const buttonRegister = document.getElementById('register-button');

const backendURL = 'http://45.81.233.26:8000';

if (inputUsername){
    // if user clicks outside the username input
    inputUsername.addEventListener('blur', async() =>{
        let username = getSanitizedElementInput('username');
        username = username.trim();
        let validUsername = checkValidUsername(username);
        
        // check username with backend
        if(!validUsername){
            changeIcon(usernameIcon, false);
            return;
        }
        const isUsernameAvailable = await checkUsernameBackend(username);
        if (!isUsernameAvailable){
            changeIcon(usernameIcon, false);
            return;
        }
        changeIcon(usernameIcon, true);
    
    });
}

const passwordRules = document.getElementById('password-rules');
let filledRules = false;

if (inputPassword){
    inputPassword.addEventListener('input', () => {
        let password = getSanitizedElementInput('password');
        password = password.trim();
        // password rules
        if (!filledRules) {
            fillPasswordRules();
            filledRules = true;
        }
        // check valid password 
        // isTyping is true so that popup does`t show during typing
        if (checkValidPassword(password)){
            // change lock icon
            changeIcon(lockIcon, true);
            // hide password rules
            passwordRules.classList.remove('visible');
            passwordRules.classList.add('hidden');
        } else {
            // change lock icon back
            changeIcon(lockIcon, false);
            changeIcon(lockIconRepeated,false);
            // show password rules
            passwordRules.classList.remove('hidden');
            passwordRules.classList.add('visible');
        }
        // clear repeat password
        inputPasswordRepeated.value = '';
    });
}

if (inputPasswordRepeated){
    inputPasswordRepeated.addEventListener('input', () => {
        let password = getSanitizedElementInput('password');
        let repeatedPassword = getSanitizedElementInput('repeated-password');
        password = password.trim();
        repeatedPassword = repeatedPassword.trim();

        if(checkPasswordMatch(password, repeatedPassword)){
            changeIcon(lockIconRepeated, true);
        } else {
            changeIcon(lockIconRepeated, false);
        }
    });
}
if(lockIcon){
    lockIcon.addEventListener('click', () => {
        if (inputPassword.type === 'password') {
            inputPassword.type = 'text';
            lockIcon.classList.remove('fa-lock');
            lockIcon.classList.add('fa-lock-open');
        } else {
            inputPassword.type = 'password';
            lockIcon.classList.remove('fa-lock-open');
            lockIcon.classList.add('fa-lock');
        }
    });
}
if(lockIconRepeated){
    lockIconRepeated.addEventListener('click', () => {
        if (inputPasswordRepeated.type === 'password') {
            inputPasswordRepeated.type = 'text';
            lockIconRepeated.classList.remove('fa-lock');
            lockIconRepeated.classList.add('fa-lock-open');
        } else {
            inputPasswordRepeated.type = 'password';
            lockIconRepeated.classList.remove('fa-lock-open');
            lockIconRepeated.classList.add('fa-lock');
        }
    });
}
if(buttonRegister){
    buttonRegister.addEventListener('click', async () =>{
        let username = getSanitizedElementInput('username');
        let password = getSanitizedElementInput('password');
        let repeat = getSanitizedElementInput('repeated-password');
        username = username.trim();
        password = password.trim();
        repeat = repeat.trim();

        await sendRegister(username, password, repeat);
    });
}

export function checkValidPassword(password){
    // Not empty
    if (password === ''){
        showPopup("Password can not be empty");
        return false;
    }
    // Length 12 - 30
    const minLength = 12;
    const maxLength = 30;
    const passwordLength = password.length;
    if (passwordLength < minLength || passwordLength > maxLength){
        showPopup("Password doesn't meet length requirements");
        return false;
    }
    // contains no space
    if (password.includes(' ')){
        showPopup("Password can't contain spaces");
        return false;
    }
    // password contains at least 1 capital letter, 1 number, 1 special character
    let specialCharacter = false;
    let containsDigit = false;
    let containsCapitalLetter = false;
    const specialChars = "!#$%&'()*+,-./:;<=>?@[\\]^_`{|}~\"";

    for (let i = 0; i < password.length; i++) {
        const char = password[i];

        if (!specialCharacter && specialChars.includes(char)) {
            specialCharacter = true;
        }
        if (!containsDigit && !isNaN(parseInt(char))) {
        containsDigit = true;
        }
        if (!containsCapitalLetter && /[A-Z]/.test(char)) {
        containsCapitalLetter = true;
        }
    }

    if (!specialCharacter || !containsDigit || !containsCapitalLetter) {
        showPopup("Password doesn't meet security requirements");
        return false;
    }
    hidePopup();
    return true;
}

export function checkPasswordMatch(password, repeatedPassword){
    if (password === repeatedPassword){
        hidePopup();
        return true;
    }
    showPopup("Passwords don't match");
    return false;
}
// Return the cleaned user input to avoid malicious XSS attacks if later inserted in HTML
function getSanitizedElementInput(elementId){
    const input = document.getElementById(elementId).value;
    if(!input){
        return '';
    }
    return DOMPurify.sanitize(input);
}

// change color of icon when input is valid
export function changeIcon(iconElement, isValid){
    if (!iconElement){
        return;
    }
    if (isValid){
        iconElement.classList.add('valid');
    } else {
        iconElement.classList.remove('valid');
    }
}
function fillPasswordRules(){
    const rules = [
        "At least 12 characters",
        "At least 1 uppercase letter",
        "At least 1 number",
        "At least 1 special character",
        "No space allowed"
    ];
    const ul = document.createElement('ul');
    for (let i = 0; i < rules.length; i++) {
        const li = document.createElement('li');
        li.textContent = `${rules[i]}`;
        ul.appendChild(li);
    }
    passwordRules.appendChild(ul);
}
export function checkValidUsername(username){
    const maxLength = 30;
    const minLength = 3;
    let usernameLength = username.length;
    if (usernameLength < minLength || usernameLength > maxLength){
        // feedback in popup
        showPopup("Username length should be between 3 and 30");
        return false;
    }
    hidePopup();
    return true;
}
export function showPopup(message){
    const popup = document.getElementById('server-feedback');
    if (!popup){
        return;
    }
    popup.textContent = message;
    popup.classList.remove('hidden');
    popup.classList.add('visible');
}
export function hidePopup(){
    const popup = document.getElementById('server-feedback');
    if (!popup){
        return;
    }
    popup.classList.remove('visible');
    popup.classList.add('hidden');
}
// function needs to be async when calling await
export async function checkUsernameBackend(username){
    try {
        const res = await fetch(`${backendURL}/valid_username?username=${encodeURIComponent(username)}`);

        if (!res.ok) {
            showPopup("Server not available");
            return false;
        }
        const data = await res.json();

        if (data.valid) {
            hidePopup();
            return true;
        } else {
            if (data.reason === "taken") {
                showPopup("Username is already taken");
            }
            if (data.reason === "length") {
                showPopup("Username length should be between 3 and 30");
            }
            else {
                let message = "Username not available: " + data.reason;
                showPopup(message);
            }
            return false;
        }

    } catch (err) {
        console.error("Fehler beim Abrufen:", err);
        showPopup("Server not available");
        return false;
    }
}

async function checkBeforeRegister(username, password, repeat){
    let validUsername = false;
    let validPassword = false;
    let rightRepeatedPassword = false;

    // check username 
    if(checkValidUsername(username)){
        // check username backend
        const isUsernameAvailable = await checkUsernameBackend(username);
        if (isUsernameAvailable) {
            validUsername = true;
        }
    }
    // check password 
    if (checkValidPassword(password)){
        validPassword = true;
    }
    // check match password and repeated password
    if (checkPasswordMatch(password, repeat)){
        rightRepeatedPassword = true;
    } 

    if (validUsername && validPassword && rightRepeatedPassword){
        return true;
    }
    return false; 
}

async function sendRegister(username, password, repeat) {
    const validRegister = await checkBeforeRegister(username,password, repeat);

    if(!validRegister){
        return;
    }
    fetch(`${backendURL}/register`, {
        method: "POST",
        headers: { "Content-Type": "application/json"},
        body: JSON.stringify({ "username": username,"password": password})
    })
    .then(res => {
        // if status_code is 400
        if (!res.ok){
            return res.json().then(data =>{
                showPopup(data.detail);
                return;
            })
        }
        return res.json();

    })
    .then(data =>{
        alert("Registration was successful");
        window.location.href="login.html";
    })
    .catch(err => {
        console.error(err);
        showPopup("Server not available")});   
}