import mongomock
import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
import time
from datetime import datetime, timedelta
from jose import jwt
from src.main import app, get_users_collection, verify_token, TOKEN_KEY, ALGORITHM
from src.main import calculate_account_age_in_days
from src.main import MAX_KILLS, MAX_DEATHS, MAX_PLAYTIME_MINS, ALLOWED_STATS_UPDATE_INTERVAL
from src.main import BEST_N_PLAYERS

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

def test_cors_headers():
    response = client.options(
        "/ping",
        headers={
            "Origin": "http://localhost:3000",
            "Access-Control-Request-Method": "GET",
            "Access-Control-Request-Headers": "Authorization",
        },
    )

    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == "http://localhost:3000"
    assert "Authorization" in response.headers["access-control-allow-headers"]
    assert response.headers["access-control-allow-credentials"] == "true"

def test_wrong_origin_cors_headers():
    response = client.options(
        "/ping",
        headers={
            "Origin": "http://localhost:9999",
            "Access-Control-Request-Method": "GET",
            "Access-Control-Request-Headers": "Authorization",
        },
    )

    # allow-origin header has to be empty, so that access is denied
    assert response.headers.get("access-control-allow-origin") is None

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

def test_invalid_username_length():
    # username too short
    res1 = client.post("/register", json = {"username": "pc", "password": "SafePa55word_123"})
    assert res1.status_code == 400
    
    # username too long 
    res2 = client.post("/register", json = {"username": "Alexander ist der Schlauste auf der Welt", "password": "SafePa55word_123"})
    assert res2.status_code == 400

    # username contains space
    res3 = client.post("/register", json = {"username": "Test User", "password": "SafePa55word_123"})
    assert res3.status_code == 400

    # username contains special character
    res4 = client.post("/register", json = {"username": "Test_User!", "password": "SafePa55word_123"})
    assert res4.status_code == 400

    # username is restricted name
    res5 = client.post("/register", json = {"username": "admin", "password": "SafePa55word_123"})
    assert res5.status_code == 400
      
def test_username_empty():
    res1 = client.post("/register", json = {"username": "   ", "password": "SafePa55word_123"})
    assert res1.status_code == 400
    
def test_duplicate_user_name():
    reset_mock_users()
    
    res1 = client.post("/register", json={
        "username": "DuplicateUser",
        "password": "SafePa55word_123"
    })
    assert res1.status_code == 200
    
    res2 = client.post("/register", json={
        "username": "DuplicateUser",
        "password": "SafePa55word_123"
    })
    assert res2.status_code == 400

def test_invalid_password():
    # password contains space
    res0 = client.post("/register", json = {"username": "Nutzer0", "password": "Passwort 12!"})
    assert res0.status_code == 400
    # password without a digit
    res1 = client.post("/register", json = {"username": "Nutzer1", "password": "passwortOhneZahl"})
    assert res1.status_code == 400
    # password without a capital letter
    res2 = client.post("/register", json = {"username": "Nutzer2", "password": "passwort987!"})
    assert res2.status_code == 400
    # password without a special character
    res3 = client.post("/register", json = {"username": "Nutzer3", "password": "passwort987A"})
    assert res3.status_code == 400
    # password too short
    res4 = client.post("/register", json = {"username": "Nutzer4", "password": "98765"})
    assert res4.status_code == 400
    # password too long 
    res5 = client.post("/register", json = {"username": "Nutzer4", "password": "DiesesPa55wortIstZuLangErfülltAberAlleAnderenAnforderungen!"})
    assert res5.status_code == 400
    # password empty 
    res6 = client.post("/register", json = {"username": "Nutzer4", "password": "     "})
    assert res6.status_code == 400

def test_username_not_available():
    reset_mock_users()
    
    res0 = client.post("/register", json={
        "username": "TestUser",
        "password": "SafePa55word_123"
    })
    assert res0.status_code == 200

    # Already taken
    res1 = client.get("/valid_username?username=TestUser")
    assert res1.status_code == 200
    assert res1.json() == {"valid": False, "reason": "taken"}

    # Username too short
    res1 = client.get("/valid_username?username=ok")
    assert res1.status_code == 200
    assert res1.json() == {"valid": False, "reason": "length"}

    # Use params to pass on URL encoded special characters
    # Username contains special character
    res1 = client.get("/valid_username", params={"username": "Test User"})
    assert res1.status_code == 200
    assert res1.json() == {"valid": False, "reason": "space"}

    # Username contains special character
    res1 = client.get("/valid_username", params={"username": "Fred!"})
    assert res1.status_code == 200
    assert res1.json() == {"valid": False, "reason": "special characters"}

    # Username is part of protected names
    res1 = client.get("/valid_username?username=admin")
    assert res1.status_code == 200
    assert res1.json() == {"valid": False, "reason": "restricted name"}

def test_username_available():
    reset_mock_users()
    
    res0 = client.post("/register", json={
        "username": "TestUser",
        "password": "SafePa55word_123"
    })
    assert res0.status_code == 200

    res1 = client.get("/valid_username?username=TestUser2")
    assert res1.status_code == 200

def test_successful_login():
    reset_mock_users()

    res = client.post("/register",
     json={
        "username": "UniqueUserName",
        "password": "SafePa55word_123"
        }
    )
    assert res.status_code == 200

    res = client.post("/login",
     json={
        "username": "UniqueUserName",
        "password": "SafePa55word_123"
        }
    )
    assert res.status_code == 200

def test_wrong_password_login():
    reset_mock_users()

    res = client.post("/register",
     json={
        "username": "UniqueUserName",
        "password": "SafePa55word_123"
        }
    )
    assert res.status_code == 200

    res = client.post("/login",
     json={
        "username": "UniqueUserName",
        "password": "Falsches_Passwort231"
        }
    )
    assert res.status_code == 401

def test_not_existing_username_login():
    reset_mock_users()

    res = client.post("/login",
     json={
        "username": "NotExistingUsername",
        "password": "Falsches_Passwort231"
        }
    )
    assert res.status_code == 401

def test_token_generation_on_login():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()

    assert "access_token" in data
    assert "refresh_token" in data
    assert data["token_type"] == "bearer"

def test_verify_token_not_working_with_random_token():
    # Random invalid token that should never work 
    token = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJUZasf12141IiLCJpYXQiOjE3NDkyNDUzNTcsImV4cCI6MTc1MDQ1NDk1N30.RUU54xdSRQ8jjxBS85HY690hoXLKdBNHFJ0wZFSgloU"

    with pytest.raises(HTTPException) as exc:
        verify_token(token)

    assert exc.value.status_code == 401
    assert "invalid" in exc.value.detail 

def test_verify_token_not_working_with_expired_token():
    now = int(time.time())
    # Create expired token
    payload = {
        "sub": "TestUser",
        "type": "access",
        "iat": now,
        "exp": now - 10 # Set expiry timestamp in the past 
    }
    # Use imported Key and Algorithm from main.py to encode
    token = jwt.encode(payload, TOKEN_KEY, algorithm=ALGORITHM)

    with pytest.raises(HTTPException) as exc:
        verify_token(token)

    assert exc.value.status_code == 401
    assert "expired" in exc.value.detail 

def test_refresh_access_token_working_with_refresh_token():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    refresh_token = data["refresh_token"]
    header = {"Authorization": f"Bearer {refresh_token}"}

    res = client.post("/refresh_access_token", headers=header)
    assert res.status_code == 200
    assert "access_token" in data
    assert data["token_type"] == "bearer"

def test_refresh_access_token_not_working_with_access_token():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    access_token = data["access_token"]
    header = {"Authorization": f"Bearer {access_token}"}

    res = client.post("/refresh_access_token", headers=header)
    assert res.status_code == 403

def test_me_route_working_with_access_token():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    access_token = data["access_token"]
    header = {"Authorization": f"Bearer {access_token}"}

    res = client.get("/me", headers=header)
    assert res.status_code == 200

def test_me_route_not_working_with_refresh_token():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "TokenTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    refresh_token = data["refresh_token"]
    header = {"Authorization": f"Bearer {refresh_token}"}

    res = client.get("/me", headers=header)
    assert res.status_code == 403

def test_account_age_calculation_working():
    # Create Date from five days ago
    five_days_ago = datetime.now() - timedelta(days=5)
    # Format to correct string
    created_at_date = five_days_ago.strftime("%Y-%m-%d %H:%M:%S")

    days = calculate_account_age_in_days(created_at_date)
    assert days == 5

def test_account_age_calculation_not_working():
    # Invalid creation date format
    created_at_date = "01.01.2025 13:45:21"

    days = calculate_account_age_in_days(created_at_date)
    # Default value is 0 
    assert days == 0

def test_account_age_route_working():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "AccountAgeTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "AccountAgeTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    access_token = data["access_token"]
    header = {"Authorization": f"Bearer {access_token}"}

    res = client.get("/account_age", headers=header)
    assert res.status_code == 200
    data = res.json()
    assert data.get("Account Age in Days") == 0

def test_user_stats_after_creation():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "StatsTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "StatsTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    access_token = data["access_token"]
    header = {"Authorization": f"Bearer {access_token}"}

    res = client.get("/user_stats", headers=header)
    assert res.status_code == 200

    data = res.json()
    assert data.get("deaths") == 0
    assert data.get("kills") == 0
    assert data.get("playtime_mins") == 0
    assert data.get("wins") == 0

def test_user_stats_not_working_with_refresh_token():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "StatsTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "StatsTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    refresh_token = data["refresh_token"]
    header = {"Authorization": f"Bearer {refresh_token}"}

    res = client.get("/user_stats", headers=header)
    assert res.status_code == 403

def test_update_user_stats_not_working():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "UpdateStatsTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/register",
     json={
        "username": "OtherUpdateStatsTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "UpdateStatsTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    access_token = data["access_token"]
    header = {"Authorization": f"Bearer {access_token}"}

    if ALLOWED_STATS_UPDATE_INTERVAL > 3:
        # Update not working because time difference between last match (creation date)
        # and now isn't big enough
        res = client.post("/update_stats", headers=header,
        json={
            "username": "UpdateStatsTestUser",
            "kills": MAX_KILLS,
            "deaths": MAX_DEATHS,
            "playtime_mins": MAX_PLAYTIME_MINS,
            "match_result": "win"
        })
        assert res.status_code == 403

    # Token Username and given Username not matching
    res = client.post("/update_stats", headers=header,
    json={
        "username": "OtherUpdateStatsTestUser",
        "kills": MAX_KILLS,
        "deaths": MAX_DEATHS,
        "playtime_mins": MAX_PLAYTIME_MINS,
        "match_result": "win"
    })
    assert res.status_code == 403

    # Too many kills
    res = client.post("/update_stats", headers=header,
    json={
        "username": "UpdateStatsTestUser",
        "kills": MAX_KILLS + 1,
        "deaths": MAX_DEATHS,
        "playtime_mins": MAX_PLAYTIME_MINS,
        "match_result": "win"
    })
    assert res.status_code == 403

    # Too many deaths
    res = client.post("/update_stats", headers=header,
    json={
        "username": "UpdateStatsTestUser",
        "kills": MAX_KILLS,
        "deaths": MAX_DEATHS + 1,
        "playtime_mins": MAX_PLAYTIME_MINS,
        "match_result": "win"
    })
    assert res.status_code == 403

    # Too much playtime
    res = client.post("/update_stats", headers=header,
    json={
        "username": "UpdateStatsTestUser",
        "kills": MAX_KILLS,
        "deaths": MAX_DEATHS,
        "playtime_mins": MAX_PLAYTIME_MINS + 1,
        "match_result": "win"
    })
    assert res.status_code == 403

    # Invalid match result
    res = client.post("/update_stats", headers=header,
    json={
        "username": "UpdateStatsTestUser",
        "kills": MAX_KILLS,
        "deaths": MAX_DEATHS,
        "playtime_mins": MAX_PLAYTIME_MINS,
        "match_result": "InvalidMatchResult"
    })
    assert res.status_code == 403

def test_update_user_stats():
    reset_mock_users()
    res = client.post("/register",
     json={
        "username": "UpdateStatsTestUser",
        "password": "SafePa55word_123"
    })
    assert res.status_code == 200

    res = client.post("/login",
      json={
        "username": "UpdateStatsTestUser",
        "password": "SafePa55word_123",
        "remember_me": True
    })
    assert res.status_code == 200

    data = res.json()
    access_token = data["access_token"]
    header = {"Authorization": f"Bearer {access_token}"}
    
    # Can only update after given interval
    # --> last match set to account creation date if user hasn't played yet
    time.sleep(ALLOWED_STATS_UPDATE_INTERVAL+1)

    res = client.post("/update_stats", headers=header,
    json={
        "username": "UpdateStatsTestUser",
        "kills": MAX_KILLS,
        "deaths": MAX_DEATHS,
        "playtime_mins": MAX_PLAYTIME_MINS,
        "match_result": "win"
    })
    assert res.status_code == 200

    res = client.get("/user_stats", headers=header)
    assert res.status_code == 200

    data = res.json()
    assert data.get("deaths") == MAX_DEATHS
    assert data.get("kills") == MAX_KILLS
    assert data.get("playtime_mins") == MAX_PLAYTIME_MINS
    assert data.get("wins") == 1


def test_best_players():
    reset_mock_users()
    # Register N Players
    for i in range(BEST_N_PLAYERS):
        res = client.post("/register",
        json={
            "username": f"BestPlayersTestUser{i}",
            "password": "SafePa55word_123"
        })
        assert res.status_code == 200
    # Can only update after given interval
    # --> last match set to account creation date if user hasn't played yet
    time.sleep(ALLOWED_STATS_UPDATE_INTERVAL+1)

    # Login and update the stats for all N Players
    for i in range(BEST_N_PLAYERS):
        res = client.post("/login",
        json={
            "username": f"BestPlayersTestUser{i}",
            "password": "SafePa55word_123",
            "remember_me": True
        })
        assert res.status_code == 200

        data = res.json()
        access_token = data["access_token"]
        header = {"Authorization": f"Bearer {access_token}"}

        res = client.post("/update_stats", headers=header,
        json={
            "username": f"BestPlayersTestUser{i}",
            "kills": MAX_KILLS,
            "deaths": MAX_DEATHS,
            "playtime_mins": MAX_PLAYTIME_MINS,
            "match_result": "win"
        })
        assert res.status_code == 200
    
    # Test successful creation of Best Players List
    res = client.get("/best_players")
    assert res.status_code == 200

    data = res.json()
    # Check if all the created players are in the list
    for i in range(BEST_N_PLAYERS):
        assert f"BestPlayersTestUser{i}" in data

    # Check to see if cached result is working
    res = client.get("/best_players")
    assert res.status_code == 200

    data = res.json()
    # Check if all the created players are still in the list
    for i in range(BEST_N_PLAYERS):
        assert f"BestPlayersTestUser{i}" in data