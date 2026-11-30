"""Pytest fixtures for isolated TextNexa backend tests."""

import os
import sys
from pathlib import Path

# Configure test settings BEFORE importing app modules
BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

TEST_DB_PATH = BACKEND_DIR / "test_textnexa.db"
os.environ["DATABASE_URL"] = f"sqlite:///{TEST_DB_PATH.as_posix()}"
os.environ["JWT_SECRET_KEY"] = "test-jwt-secret-key-at-least-32-characters-long"
os.environ["ENABLE_MODEL_DOWNLOAD"] = "false"
os.environ["PRELOAD_MODELS"] = "false"
os.environ["GROQ_API_KEY"] = ""
os.environ["ENABLE_RATE_LIMIT"] = "false"

from fastapi.testclient import TestClient  # noqa: E402
import pytest  # noqa: E402

from app.core.config import get_settings  # noqa: E402
from app.core.rate_limit import rate_limiter  # noqa: E402
from app.database.session import Base, engine  # noqa: E402
from app.main import app  # noqa: E402


@pytest.fixture(autouse=True)
def clean_database():
    """Recreate schema cleanly before each test function."""
    get_settings.cache_clear()
    rate_limiter.reset()
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    yield
    Base.metadata.drop_all(bind=engine)


@pytest.fixture()
def client():
    """FastAPI TestClient instance."""
    with TestClient(app) as c:
        yield c


@pytest.fixture()
def auth_headers(client):
    """Register a test user and return Bearer authorization headers."""
    resp = client.post(
        "/auth/register",
        json={
            "email": "tester@textnexa.dev",
            "full_name": "Test Researcher",
            "password": "StrongPassword123!",
        },
    )
    assert resp.status_code == 201, resp.text
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}
