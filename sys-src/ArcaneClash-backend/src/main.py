from datetime import datetime
from fastapi import FastAPI, Depends, HTTPException
from fastapi.security import HTTPBearer
from fastapi.middleware.cors import CORSMiddleware
from pymongo import MongoClient
from dotenv import load_dotenv
from pydantic import BaseModel
import os
import bcrypt
from jose import jwt
from jose.exceptions import ExpiredSignatureError, JWTError
import time

load_dotenv()
connection = "mongodb+srv://root:N3DSsnHZaBolpr4f@datenbanktest.mrcwt8g.mongodb.net/"
client = MongoClient(connection)
db = client.get_database("DatenbankTest")
table = db.get_collection("players")
app = FastAPI()

TOKEN_KEY = "supersecret123456" 
ALGORITHM = "HS256"

ACCESS_TOKEN_DURATION = 5 * 60 # 5 Mins
REFRESH_TOKEN_DURATION = 14 * 24 * 60 * 60 # 14 Days

TOKEN_KEY = os.getenv("TOKEN_KEY")
ALGORITHM = "HS256"

ACCESS_TOKEN_DURATION = 5 * 60 # 5 Mins
REFRESH_TOKEN_DURATION = 14 * 24 * 60 * 60 # 14 Days

app = FastAPI()

# Dev Frontend Local Hosts
# TODO Add Production Ip/Url to these allowed origins
origins = [
    "http://localhost:3000",
    "http://localhost:5500",
    "http://localhost:8000"
]

# Enable CORS Access through the browser for our frontend
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# TODO 
# Add IP based rate limiting for routes (especially register/login/refresh_access_token)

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
    remember_me: bool = True # Default

class UserData(BaseModel):
    username: str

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
        # MongoDB index on username ensures it has to be unique so throws error here
        # if user with that name still happens to exits, no matter the checks we did before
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
    min_length = 2
    max_length = 30
    length = len(password)
    if length < min_length or length > max_length:
        return False
    """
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
    """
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
def handle_token_creation(username, refresh_token):
    access_token_payload = create_token_payload(username, "access")
    access_token = jwt.encode(access_token_payload, TOKEN_KEY, algorithm=ALGORITHM)

    token_json = {
        "access_token": access_token,
    }

    # Create a refresh token if user requested one
    if refresh_token:
        refresh_token_payload = create_token_payload(username, "refresh")
        refresh_token = jwt.encode(refresh_token_payload, TOKEN_KEY, algorithm=ALGORITHM)
        token_json["refresh_token"] = refresh_token
    
    token_json["token_type"] = "bearer" # Add O2Auth2 Standard field

    return token_json

# Creates the payload for a JWT token
def create_token_payload(username, token_type):
    now = int(time.time()) # Make timestamp a round number

    # Determine how long the token will be valid for
    duration_till_expires = 0
    if token_type == "refresh":
        duration_till_expires = REFRESH_TOKEN_DURATION
    else:
        duration_till_expires = ACCESS_TOKEN_DURATION

    return {
        "sub": username, 
        "type": token_type, # Needed to check token type for different usages
        "iat": now, # Issued at timestamp
        "exp": now + duration_till_expires # Expires at timestamp
    }

def verify_token(token):
    # Decode the token and give back the errors that can occur 
    try:
        payload = jwt.decode(token, TOKEN_KEY, algorithms=ALGORITHM)
        return payload
    except ExpiredSignatureError:
        raise HTTPException(status_code=401, detail="This token has expired")
    except JWTError:
        raise HTTPException(status_code=401, detail="This token is invalid")

# FastAPI implemented way to ensure client sends a valid length token with the prefix "Bearer"
oauth2_scheme = HTTPBearer()

@app.get("/refresh_access_token")
def refresh_access_token(refresh_token = Depends(oauth2_scheme)):
    # Errors (invalid/expired) are handled by the verify_token(token) method
    payload = verify_token(refresh_token.credentials)
    username = payload.get("sub")
    token_type = payload.get("type")
    # Only let refresh tokens create new access tokens, so that no access token can infinitely refresh itself
    if token_type != "refresh":
        raise HTTPException(status_code=403, detail="Invalid token type for refresh of access token")
    if username:
        # Just generate an access token and not a new refresh token, therefore set refresh_token to False
        return handle_token_creation(username, False) 

@app.get("/me")
def return_logged_in_user(token = Depends(oauth2_scheme)):
    # Errors (invalid/expired) are handled by the verify_token(token) method
    payload = verify_token(token.credentials)
    username = payload.get("sub")
    token_type = payload.get("type")

    if token_type != "access":
        raise HTTPException(status_code=403, detail="Invalid token type for checking if logged in")
    return {"username" : username}

@app.get("/getalldata")
def getData( users_collection = Depends(get_users_collection)):
    users_cursor = users_collection.find({})
    users_list = [
    {"username": user.get("username"), "kills": user.get("kills", 0)}
    for user in users_cursor
    ]   
    return users_list

@app.post("/getmydata")
def getMyData( user : UserData, users_collection = Depends(get_users_collection)):
    users_cursor = users_collection.find_one({"username": user.username})
    if users_cursor:
        users_cursor["_id"] = str(users_cursor["_id"])
    return users_cursor

# TODO
# Security questions
# Change Password Route
# Delete Account (Website has to query the user twice if they wanna go through with that)
# (Potentially) Store Refresh Tokens in MongoDB to be able to keep track of them and revoke them on logout 
