"""Authentication, profile, and security tests."""


def test_register_login_refresh_and_me(client):
    reg = client.post(
        "/auth/register",
        json={
            "email": "alice@example.com",
            "full_name": "Alice Writer",
            "password": "Password123!",
        },
    )
    assert reg.status_code == 201
    data = reg.json()
    assert "access_token" in data
    assert "refresh_token" in data
    assert data["user"]["email"] == "alice@example.com"

    # Duplicate email rejected
    dup = client.post(
        "/auth/register",
        json={
            "email": "alice@example.com",
            "full_name": "Alice Writer",
            "password": "Password123!",
        },
    )
    assert dup.status_code == 409

    # Login succeeds
    login = client.post(
        "/auth/login",
        json={"email": "alice@example.com", "password": "Password123!"},
    )
    assert login.status_code == 200
    tokens = login.json()

    # Protected /auth/me works
    me = client.get(
        "/auth/me", headers={"Authorization": f"Bearer {tokens['access_token']}"}
    )
    assert me.status_code == 200
    assert me.json()["full_name"] == "Alice Writer"

    # Refresh token works
    refreshed = client.post(
        "/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
    )
    assert refreshed.status_code == 200
    assert refreshed.json()["access_token"]


def test_invalid_credentials_and_unauthenticated_access(client):
    client.post(
        "/auth/register",
        json={
            "email": "bob@example.com",
            "full_name": "Bob Reader",
            "password": "CorrectPassword123!",
        },
    )
    bad = client.post(
        "/auth/login",
        json={"email": "bob@example.com", "password": "WrongPassword!"},
    )
    assert bad.status_code == 401

    unauth = client.get("/auth/me")
    assert unauth.status_code == 401

    bad_token = client.get("/auth/me", headers={"Authorization": "Bearer not-a-jwt"})
    assert bad_token.status_code == 401


def test_password_change_and_forgot_reset_flow(client, auth_headers):
    # Update profile
    upd = client.put("/auth/me", json={"full_name": "Updated Name"}, headers=auth_headers)
    assert upd.status_code == 200
    assert upd.json()["full_name"] == "Updated Name"

    # Change password
    chg = client.post(
        "/auth/change-password",
        json={
            "current_password": "StrongPassword123!",
            "new_password": "NewStrongPassword456!",
        },
        headers=auth_headers,
    )
    assert chg.status_code == 200

    # Forgot & reset password
    forgot = client.post("/auth/forgot-password", json={"email": "tester@textnexa.dev"})
    assert forgot.status_code == 200
    token = forgot.json()["reset_token_preview"]
    assert token

    reset = client.post(
        "/auth/reset-password",
        json={
            "email": "tester@textnexa.dev",
            "reset_token": token,
            "new_password": "FinalPassword789!",
        },
    )
    assert reset.status_code == 200

    login = client.post(
        "/auth/login",
        json={"email": "tester@textnexa.dev", "password": "FinalPassword789!"},
    )
    assert login.status_code == 200
