let username = document.getElementById("username_box");
let password = document.getElementById("password_box");
let repeat = document.getElementById("repeat_box");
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