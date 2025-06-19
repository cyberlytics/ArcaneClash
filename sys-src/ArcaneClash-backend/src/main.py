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

# Don't query and calculate best players again for every request --> in memory cache
BEST_N_PLAYERS = 10 # Best N players that get returned
cached_best_players = None
best_players_last_updated_timestamp = 946681200 # Default to a timestamp always older than cache lifetime (2000-01-01)
BEST_PLAYERS_CACHE_CYCLE = 30 * 60 # 30 Mins
# Which stat (kills, death, playtime_mins, kd_ratio, wins) to determine best players
DETERMINE_BEST_PLAYERS_BY = "wins"

# Stats update constants, deny request if user update is bigger than those
MAX_KILLS = 20
MAX_DEATHS = 20
MAX_PLAYTIME_MINS = 60
# User can't update stats faster than this
ALLOWED_STATS_UPDATE_INTERVAL = 30 # 30 Seconds

app = FastAPI()

# Dev Frontend Local Hosts
# TODO Add Production Ip/Url to these allowed origins
origins = [
    "http://localhost:3000",
    "http://localhost:5500",
    "http://127.0.0.1:3000",
    "http://127.0.0.1:5500"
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

class UserStatUpdate(BaseModel):
    username: str
    kills: int
    deaths: int
    playtime_mins: float
    # Make match result a string instead of just incrementing by whatever number the user gives
    # --> safety measure to not being able to boost win counter in one request
    match_result: str

@app.post("/register")
def create_user(user: UserCreate, users_collection = Depends(get_users_collection)):
    # Using a Pydantic Model ensures we only process input where no field is missing
    
    user.username = user.username.strip()
    if not user.username:
        raise HTTPException(status_code=400, detail="Username can not be empty")
    
    if not valid_username_length(user.username):
        raise HTTPException(status_code=400, detail="Username doesn't meet length requirements")
    
    # Username can't contain any space
    space = " "
    if space in user.username:
        raise HTTPException(status_code=400, detail="Username can't contain space")

    # Dont allow special characters (especially $) to not allow harmful mongo query injection
    if not valid_username_special_chars(user.username):
        raise HTTPException(status_code=400, detail="Username can't contain special characters")
    
    if not valid_username_restricted_names(user.username):
        raise HTTPException(status_code=400, detail="This username is protected and can't be used")
    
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
    user_dict["game_stats"] = {
        "wins": 0,
        "kills": 0,
        "deaths": 0,
        "playtime_mins": 0, # Stored in minutes
        "last_played_at": datetime.today().strftime('%Y-%m-%d %H:%M:%S') # Default to account creation timestamp
    }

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
    space = " "
    if space in username:
        return {"valid": False, "reason": "space"}
    if not valid_username_special_chars(username):
        return {"valid": False, "reason": "special characters"}
    if not valid_username_restricted_names(username):
        return {"valid": False, "reason": "restricted name"}
    if not available_username(username, users_collection):
        return {"valid": False, "reason": "taken"}
    # Only valid username if no criteria of the above met
    return {"valid": True}

def available_username(username, users_collection):
    same_username = users_collection.find_one({"username": username})
    if same_username:
        return False
    return True

def valid_username_special_chars(username):
    special_chars = "!#$%&'()*+,-./:;<=>?@[\\]^_`{|}~\""
    for char in username:
        if char in special_chars:
            return False
    return True

def valid_username_restricted_names(username):
    protected_names = ["admin", "root", "superuser", "api", "mongo", "system", "config", "local", "support", "help", "moderator", "mod", "staff", "test", "helper", "oplog.rs", "me", "login", "register", "staff"]

    if username.lower() in protected_names:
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
    
    # Check valid username again so that no query runs if username could potentially be harmful
    if not valid_username_special_chars or not valid_username_restricted_names:
        raise HTTPException(status_code=401, detail="Invalid username or password")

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

@app.get("/account_age")
def return_account_age(token = Depends(oauth2_scheme), users = Depends(get_users_collection)):
    payload = verify_token(token.credentials)
    username = payload.get("sub")
    token_type = payload.get("type")

    if token_type != "access":
        raise HTTPException(status_code=403, detail="Invalid token type for requesting account age")
    
    user = users.find_one({"username": username})
    if user: # Check if that user still exists in the database
        created_at_date = user.get("created_at")
        account_age = calculate_account_age_in_days(created_at_date)
        return {"Account Age in Days": account_age}
    
    raise HTTPException(status_code=403, detail="User not found")

# Works with a time format (YYYY-MM-dd HH:MM:ss)
def calculate_account_age_in_days(created_at_date):
    try:
        # Convert Date and Time to Unix Timestamp
        created_at_datetime= datetime.strptime(created_at_date, "%Y-%m-%d %H:%M:%S")
        created_at_unix_timestamp = int(created_at_datetime.timestamp())
        # Current Timestamp
        now = int(time.time())
        # Calculate how many full days have passed 
        account_age_days = (now - created_at_unix_timestamp) // (60 * 60 * 24) # Days
        return account_age_days
    except ValueError: # Handle wrong datetime format
        return 0

@app.get("/user_stats")
def return_user_stats(token = Depends(oauth2_scheme), users = Depends(get_users_collection)):
    payload = verify_token(token.credentials)
    username = payload.get("sub")
    token_type = payload.get("type")

    if token_type != "access":
        raise HTTPException(status_code=403, detail="Invalid token type for requesting user stats")
    
    user = users.find_one({"username": username})
    if user: # Check if that user still exists in the database
        stats = user.get("game_stats")
        return stats
    
    raise HTTPException(status_code=403, detail="User not found")

@app.post("/update_stats")
def update_user_stats(user_stats: UserStatUpdate, token = Depends(oauth2_scheme), users = Depends(get_users_collection)):
    payload = verify_token(token.credentials)
    username = payload.get("sub")
    token_type = payload.get("type")

    # Check if request is valid
    if token_type != "access":
        raise HTTPException(status_code=403, detail="Invalid token type for updating user stats")
    if username != user_stats.username:
        raise HTTPException(status_code=403, detail="Can only update stats for user referenced in the token")
    # Sanity check of values to be updated
    if user_stats.kills > MAX_KILLS or user_stats.deaths > MAX_DEATHS or user_stats.playtime_mins > MAX_PLAYTIME_MINS:
        raise HTTPException(status_code=403, detail="Denied unreasonably high update of stats")
    # Only accept request with given match result
    if user_stats.match_result not in ("win", "loss", "draw"):
        raise HTTPException(status_code=403, detail="Invalid match result")
    
    user = users.find_one({"username": username})
    if not user: # Check if that user still exists in the database
        raise HTTPException(status_code=403, detail="User not found")
    
    stats = user.get("game_stats")
    last_played_timestamp = datetime.strptime(stats.get("last_played_at"), "%Y-%m-%d %H:%M:%S")
    last_played_unix_timestamp = int(last_played_timestamp.timestamp()) 
    # Check if user is requesting game stat updates too quickly (faster than a round can finish)
    # Stat updates have to be further apart than given time
    if (int(time.time()) - last_played_unix_timestamp) < ALLOWED_STATS_UPDATE_INTERVAL:
        raise HTTPException(status_code=403, detail="You're requesting game stats updates too quickly")

    # Update win counter by one if match result is win
    wins = 1 if user_stats.match_result == "win" else 0

    users.update_one(
    {"username": username}, 
    {
        "$inc": {
            "game_stats.kills": user_stats.kills,
            "game_stats.deaths": user_stats.deaths,
            "game_stats.playtime_mins": round(user_stats.playtime_mins,2),
            "game_stats.wins": wins
        },
        "$set": {
            "game_stats.last_played_at": datetime.today().strftime('%Y-%m-%d %H:%M:%S')
        }
    })   

    return {"message": "Game stats updated successfully"}


@app.get("/best_players")
def get_best_players(users_collection = Depends(get_users_collection)):
    # Check to see if memory has best players cached
    if cached_best_players is not None:
        # If no timestamp exists update the best players anyways
        if best_players_last_updated_timestamp is None:
            calculate_best_players(users_collection)
        else:
            now = int(time.time())  # Current timestamp
            seconds_since_last_updated = now - best_players_last_updated_timestamp
            # Check if enough time has passed to update the best players again
            if seconds_since_last_updated > BEST_PLAYERS_CACHE_CYCLE:
                calculate_best_players(users_collection)
    else:
        calculate_best_players(users_collection)

    # If calculation doesn't produce a best players list return an error
    if cached_best_players is None:
        raise HTTPException(status_code=503, detail="Failed to provide a list of the best players")
    
    return cached_best_players

def calculate_best_players(users_collection):
    global cached_best_players, best_players_last_updated_timestamp
    # Fetch all users
    users = list(users_collection.find()) # List to make them into in memory object
    players = []

    # Check if all the stats are there
    for user in users:
        username = user.get("username")
        if not username: # Skip user if there is no username
            continue
        stats = user.get("game_stats")
        if not stats: # Skip user if stats don't exist
            continue 
        deaths = stats.get("deaths", 0)
        kills = stats.get("kills", 0)
        # Set default Kill/Death Ratio to number of kills user has 
        kd_ratio = kills
        if deaths != 0: # Only calculate kd if user has 1 or more deaths  
            kd_ratio = round(kills / deaths, 2)

        players.append((username,
        {
            "kills": kills,
            "deaths": deaths,
            "kd_ratio": kd_ratio,
            "wins": stats.get("wins", 0),
            "playtime_mins": stats.get("playtime_mins", 0)
        }
        ))
    
    # Abort if no players are left 
    if players == []:
        cached_best_players = None
        best_players_last_updated_timestamp = int(time.time())
        return
    # Check if the field constant is in the first player stats
    if DETERMINE_BEST_PLAYERS_BY not in players[0][1]:
        cached_best_players = None
        best_players_last_updated_timestamp = int(time.time())
        print("Constant for best players determination isn't in stats!")
        return
    
    # Sort by the field of interest fo the best player
    players.sort(key=lambda tuple: tuple[1][DETERMINE_BEST_PLAYERS_BY], reverse=True)

    # Select top N players
    best_players = players[0:BEST_N_PLAYERS]
    # Format into a proper JSON structure
    best_players_dict = {username: stats for username, stats in best_players}

    # Update the cache
    cached_best_players = best_players_dict
    # Update the last updated time
    best_players_last_updated_timestamp = int(time.time())

# TODO
# Security questions
# Change Password Route
# Delete Account (Website has to query the user twice if they wanna go through with that)
# (Potentially) Store Refresh Tokens in MongoDB to be able to keep track of them and revoke them on logout 
