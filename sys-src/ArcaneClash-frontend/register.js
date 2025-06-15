const inputPassword = document.getElementById('password');
const inputPasswordRepeated = document.getElementById('repeated-password');
const inputUsername = document.getElementById('username');
const lockIcon = document.getElementById('lock-icon');
const lockIconRepeated = document.getElementById('lock-icon-repeated');
const usernameIcon = document.getElementById('username-icon');
const buttonRegister = document.getElementById

const backendURL = 'http://127.0.0.1:8000';

if (inputUsername){
    // if user clicks outside the username input
    // event handler is async so we can await backend response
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

        const lockIconRepeated = document.getElementById('lock-icon-repeated');
        if(checkPasswordMatch(password, repeatedPassword)){
            changeIcon(lockIconRepeated, true);
        } else {
            changeIcon(lockIconRepeated, false);
        }
    });
}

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

export function checkValidPassword(password){
    // Not empty
    if (password === ''){
        return false;
    }
    // Length 12 - 30
    const minLength = 12;
    const maxLength = 30;
    const passwordLength = password.length;
    if (passwordLength < minLength || passwordLength > maxLength){
        return false;
    }
    // contains no space
    if (password.includes(' ')){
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
        return false;
    }
    return true;
}

function checkPasswordMatch(password, repeatedPassword){
    if (password === repeatedPassword){
        return true;
    }
    return false;
}

// Return the cleaned user input to avoid malicious XSS attacks 
function getSanitizedElementInput(elementId){
    const input = document.getElementById(elementId).value;
    if(!input){
        return '';
    }
    return DOMPurify.sanitize(input);
}

// change color of icon when input is valid
function changeIcon(iconElement, isValid){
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
function checkValidUsername(username){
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
async function checkUsernameBackend(username){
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
            return false;
        }

    } catch (err) {
        console.error("Fehler beim Abrufen:", err);
        showPopup("Server not available");
        return false;
    }
}
function sendRegister() {
    if(password.value != repeat.value){
        console.log("Password doesnt match");
    }
    else{
        fetch("http://localhost:8000/register", {
  method: "POST",
  headers: {
    "Content-Type": "application/json"
  },
  body: JSON.stringify({ username : username.value,
        password : password.value })
})
.then(res => res.json())
.then(data => console.log(data))
.catch(err => console.error(err));
    }
}