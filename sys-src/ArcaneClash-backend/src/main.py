from datetime import datetime
from fastapi import FastAPI, Depends, HTTPException
from pymongo import MongoClient
from dotenv import load_dotenv
from pydantic import BaseModel
import os
import bcrypt
from jose import jwt
import time

load_dotenv()
uri = os.getenv("MONGO_DB_URI")
client = MongoClient(uri)
db = client.get_database("arcaneclash")

TOKEN_KEY = os.getenv("TOKEN_KEY")
ALGORITHM = "HS256"

ACCESS_TOKEN_DURATION = 5 * 60 # 5 Mins
REFRESH_TOKEN_DURATION = 14 * 24 * 60 * 60 # 14 Days

app = FastAPI()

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

class UserLogin(BaseModel):
    username: str
    password: str
    remember_me: bool = False # Default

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


@app.post("/login")
def login(user: UserLogin, users=Depends(get_users_collection)):
    
    db_user = users.find_one({"username": user.username})

    if not db_user: # Check if user with that name exists
        raise HTTPException(status_code=401, detail="Invalid username or password")
    
    db_pw = db_user["password"] # DB stores bytes already
    pw_bytes = user.password.encode("utf-8")

    if not bcrypt.checkpw(pw_bytes, db_pw): # Check if password is valid
        raise HTTPException(status_code=401, detail="Invalid username or password")
    
    return handle_token_creation(user.username, user.remember_me)

# Returns a json with either one or two tokens 
def handle_token_creation(username, remember_me):
    access_token_payload = create_token_payload(username, ACCESS_TOKEN_DURATION)
    access_token = jwt.encode(access_token_payload, TOKEN_KEY, algorithm=ALGORITHM)

    token_json = {
        "access_token": access_token,
    }

    if remember_me:
        refresh_token_payload = create_token_payload(username, REFRESH_TOKEN_DURATION)
        refresh_token = jwt.encode(refresh_token_payload, TOKEN_KEY, algorithm=ALGORITHM)
        token_json["refresh_token"] = refresh_token
    
    token_json["token_type"] = "bearer" # Add O2Auth2 Standard field

    return token_json

# Creates the payload for a JWT token
def create_token_payload(username, duration_till_expires):
    now = time.time()
    return {
        "sub": username,
        "exp": now + duration_till_expires
    }

# TODO
# Security questions
# Change Password Route
