 let username = document.getElementById("username_box");
 let password = document.getElementById("password_box");
 let createToken = document.getElementById("check_box").checked;
 console.log( document.getElementById("check_box").checked)
 async function sendLogin(){
    const response = await fetch("http://localhost:8000/login", {
      method: "POST",
      headers: {
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        username: username.value,
        password: password.value,
        remember_me: createToken
      })
    });
    if(response.ok){
        let data = await response.json()
        localStorage.setItem("token", data.access_token);
        window.location.href = "index.html"
        

    }
    else{
        console.log("Something went wrong")
        alert("Something went wrong please try again");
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