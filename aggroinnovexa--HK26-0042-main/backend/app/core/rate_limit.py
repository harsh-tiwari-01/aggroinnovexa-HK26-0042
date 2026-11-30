"""Sliding-window in-memory rate limiter for API endpoints."""

from collections import defaultdict, deque
import threading
import time
from typing import Deque, Dict

from fastapi import HTTPException, Request, status

from app.core.config import get_settings


class SlidingWindowRateLimiter:
    """Thread-safe sliding-window rate limiter keyed by client identifier."""

    def __init__(self, max_requests: int = 60, window_seconds: int = 60) -> None:
        self.max_requests = max_requests
        self.window_seconds = window_seconds
        self._hits: Dict[str, Deque[float]] = defaultdict(deque)
        self._lock = threading.Lock()

    def check(self, key: str) -> None:
        """Record a request for `key` and raise 429 if limit is exceeded."""
        now = time.monotonic()
        cutoff = now - self.window_seconds
        with self._lock:
            queue = self._hits[key]
            while queue and queue[0] <= cutoff:
                queue.popleft()
            if len(queue) >= self.max_requests:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Rate limit exceeded. Please wait a moment before retrying.",
                )
            queue.append(now)

    def reset(self) -> None:
        """Clear all recorded rate-limit buckets."""
        with self._lock:
            self._hits.clear()


rate_limiter = SlidingWindowRateLimiter(
    max_requests=get_settings().RATE_LIMIT_PER_MINUTE,
    window_seconds=60,
)


def enforce_rate_limit(request: Request) -> None:
    """FastAPI dependency enforcing per-IP rate limiting when enabled."""
    settings = get_settings()
    if not settings.ENABLE_RATE_LIMIT:
        return
    forwarded = request.headers.get("X-Forwarded-For")
    client_ip = (
        forwarded.split(",")[0].strip()
        if forwarded
        else (request.client.host if request.client else "unknown")
    )
    rate_limiter.max_requests = settings.RATE_LIMIT_PER_MINUTE
    rate_limiter.check(client_ip)
