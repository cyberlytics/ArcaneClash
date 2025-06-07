const inputPassword = document.getElementById('password');
const inputPasswordRepeated = document.getElementById('repeated-password');
const inputUsername = document.getElementById('username');

inputPassword.addEventListener('input', () => {
    const password = document.getElementById('password').value;
    const lockIcon = document.getElementById('lock-icon');

    // check valid password
    if (checkValidPassword(password)){
        // change lock icon
        lockIcon.classList.add('valid');
    } else {
        // change lock icon back
        lockIcon.classList.remove('valid');
    }
})

inputPasswordRepeated.addEventListener('input', () => {
    const password = document.getElementById('password').value;
    const repeatedPassword = document.getElementById('repeated-password').value;
    password.trim();
    repeatedPassword.trim();

    const lockIconRepeated = document.getElementById('lock-icon-repeated');
    if(checkPasswordMatch(password, repeatedPassword)){
        lockIconRepeated.classList.add('valid');
    } else {
        lockIconRepeated.classList.remove('valid');
    }
})

function checkValidPassword(password){
    // Not empty
    if (password.value === ''){
        return false;
    }
    // Length 12 - 30
    minLength = 12;
    maxLength = 30;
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