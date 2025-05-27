import mongomock
from fastapi.testclient import TestClient
from src.main import app, get_users_collection

# Mock the MongoDB
mock_users = mongomock.MongoClient()["testdb"]["users"]

# Override users with mock users
def override_get_users_collection():
    return mock_users

# Clear the exisiting users in mock users
def reset_mock_users():
    mock_users.delete_many({})

app.dependency_overrides[get_users_collection] = override_get_users_collection

client = TestClient(app)

def test_ping_success():
    res = client.get("/ping")
    assert res.status_code == 200

def test_register_success():
    reset_mock_users()

    res = client.post("/register",
     json={
        "username": "UniqueUserName",
        "password": "SafePa55word_123"
        }
    )
    assert res.status_code == 200

def test_register_missing_field():
    reset_mock_users()

    res = client.post("/register",
     json={
        "password": "SafePa55word_123"
        }
    )
    # Code for Unprocessable Content = missing field
    assert res.status_code == 422

# TODO Implement test for secure password, duplicate user name...