"""Tests for rate limiting and Alembic migration metadata integrity."""

from alembic.config import Config
from alembic.script import ScriptDirectory

from app.core.rate_limit import SlidingWindowRateLimiter


def test_sliding_window_rate_limiter_enforces_limit():
    limiter = SlidingWindowRateLimiter(max_requests=3, window_seconds=60)
    limiter.check("127.0.0.1")
    limiter.check("127.0.0.1")
    limiter.check("127.0.0.1")
    try:
        limiter.check("127.0.0.1")
        assert False, "Expected HTTPException 429 on 4th request"
    except Exception as exc:
        assert getattr(exc, "status_code", None) == 429


def test_alembic_initial_migration_loads_cleanly():
    cfg = Config("alembic.ini")
    script = ScriptDirectory.from_config(cfg)
    heads = script.get_heads()
    assert heads == ["0001_initial_schema"]
