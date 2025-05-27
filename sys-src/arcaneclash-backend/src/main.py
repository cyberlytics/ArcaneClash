from fastapi import FastAPI, Depends, HTTPException
from pymongo import MongoClient
from dotenv import load_dotenv
from pydantic import BaseModel
import os

load_dotenv()
uri = os.getenv("MONGO_DB_URI")
client = MongoClient(uri)
db = client.get_database("arcaneclash")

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

@app.post("/register")
def create_user(user: UserCreate, users_collection = Depends(get_users_collection)):
    # Using a Pydantic Model ensures we only process input where no field is missing
    
    if not valid_username(user.username):
        raise HTTPException(status_code=400, detail="User already registered")
    
    if not valid_password(user.password):
        raise HTTPException(status_code=400, detail="Password doesn't meet security requirements")

    user_dict = user.model_dump()
    user_dict["password"] = hash_password(user.password)

    try:
        users_collection.insert_one(user_dict)
    except Exception as e:
        raise HTTPException(status_code=400, detail=e)

    return {"message" : "User was created successfully"}

# TODO Implement

def valid_username(username):
    return True

def valid_password(password):
    return True

def hash_password(password):
    return password
