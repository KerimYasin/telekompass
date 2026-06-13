import redis.asyncio as redis

from app.core.config import settings


redis_client = redis.from_url(
    settings.redis_dsn,
    encoding="utf-8",
    decode_responses=True,
)
