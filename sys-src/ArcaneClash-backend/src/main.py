from datetime import datetime
from fastapi import FastAPI, Depends, HTTPException
from pymongo import MongoClient
from dotenv import load_dotenv
from pydantic import BaseModel
import os
import bcrypt

from fastapi.middleware.cors import CORSMiddleware

load_dotenv()
uri = os.getenv("MONGO_DB_URI")
client = MongoClient(uri)
db = client.get_database("arcaneclash")

app = FastAPI()

app.add_middleware(
    CORSMiddleware,
    # change localhost
    allow_origins=["http://localhost:5500"],
    allow_credentials=True,
    allow_methods=["GET","POST"],
    allow_headers=["*"],
)

# Collection is used as a dependency to mock it in testing
def get_users_collection():
    return db["users"]

# Test ping
@app.get("/ping")
def ping():
    try:
        client.admin.command("ping")
        return {"message" : "Connection successful"}
    except Exception as e:
        raise HTTPException(status_code=500, detail=e)

class UserCreate(BaseModel):
    username: str
    password: str

@app.post("/register")
def create_user(user: UserCreate, users_collection = Depends(get_users_collection)):
    # Using a Pydantic Model ensures we only process input where no field is missing
    
    user.username = user.username.strip()
    if not user.username:
        raise HTTPException(status_code=400, detail="Username can not be empty")
    
    if not valid_username_length(user.username):
        raise HTTPException(status_code=400, detail="Username doesn't meet length requirements")
    
    if not available_username(user.username, users_collection):
        raise HTTPException(status_code=400, detail="User already registered")
    
    user.password = user.password.strip()
    if not user.password:
        raise HTTPException(status_code=400, detail="Password can not be empty")
    
    if not valid_password(user.password):
        raise HTTPException(status_code=400, detail="Password doesn't meet security requirements")

    user_dict = user.model_dump()
    user_dict["password"] = hash_password(user.password)
    # Add timestamp to creation to determine account age
    user_dict["created_at"] = datetime.today().strftime('%Y-%m-%d %H:%M:%S')

    try:
        users_collection.insert_one(user_dict)
    except Exception as e:
        raise HTTPException(status_code=400, detail=e)

    return {"message" : "User was created successfully"}

@app.get("/valid_username")
def is_username_valid(username: str, users_collection = Depends(get_users_collection)):
    if not valid_username_length(username):
        return {"valid": False, "reason": "length"}
    if not available_username(username, users_collection):
        return {"valid": False, "reason": "taken"}
    return {"valid": True}

def available_username(username, users_collection):
    same_username = users_collection.find_one({"username": username})
    if same_username:
        return False
    return True

def valid_username_length(username):
    length = len(username)
    min_length = 3
    max_length = 30
    
    if length < min_length or length > max_length:
        return False
    return True

def valid_password(password):
    min_length = 12
    max_length = 30
    length = len(password)
    if length < min_length or length > max_length:
        return False
    
    # password can not contain space
    space = " "
    if space in password:
        return False
    
    # password contains at least 1 capital letter, 1 number, 1 special character
    special_character = False
    contains_digit = False
    contains_capital_letter = False
    special_chars = "!#$%&'()*+,-./:;<=>?@[\\]^_`{|}~\""
    
    for char in password:
        if not special_character and char in special_chars:
            special_character = True
        if char.isdigit():
            contains_digit = True
        if char.isupper():
            contains_capital_letter = True
            
    if not special_character or not contains_digit or not contains_capital_letter:
        return False
    
    return True

def hash_password(password):
    # Source https://www.geeksforgeeks.org/hashing-passwords-in-python-with-bcrypt/
    password_bytes = password.encode('utf-8')
    salt = bcrypt.gensalt()
    hashed_password = bcrypt.hashpw(password_bytes, salt)
    return hashed_password

# TODO
# Security questions
# Login Routes
# Change Password Route
