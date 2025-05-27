from fastapi import FastAPI, HTTPException
from motor.motor_asyncio import AsyncIOMotorClient
from dotenv import load_dotenv
from pydantic import BaseModel
import os

load_dotenv()
uri = os.getenv("MONGO_DB_URI")
client = AsyncIOMotorClient(uri)
db = client.get_database("arcaneclash")
users_collection = db.get_collection("users")

app = FastAPI()

# Test ping
@app.get("/ping")
async def ping():
    try:
        await client.admin.command("ping")
        print("Successful")
        return {"message" : "Connection successful"}
    except Exception as e:
        raise HTTPException(status_code=500, detail=e)

class UserCreate(BaseModel):
    username: str
    password: str

@app.post("/register")
async def create_user(user: UserCreate):

    if not valid_username(user.username):
        raise HTTPException(status_code=400, detail="User already registered")
    
    if not valid_password(user.password):
        raise HTTPException(status_code=400, detail="Password doesn't meet security requirements")

    user_dict = user.model_dump()
    user_dict["password"] = hash_password(user.password)

    await users_collection.insert_one(user_dict)

    return {"message" : "User was created successfully"}

def valid_username(username):
    return True

def valid_password(password):
    return True

def hash_password(password):
    return password
