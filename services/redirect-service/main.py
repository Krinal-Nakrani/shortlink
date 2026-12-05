import logging
import os
import time
import uuid

import redis
from fastapi import FastAPI, HTTPException, Request, Response
from fastapi.responses import RedirectResponse
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

REDIS_URL = os.getenv("REDIS_URL", "redis://localhost:6379/0")
STREAM_NAME = os.getenv("STREAM_NAME", "clicks")

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger("redirect-service")

app = FastAPI(title="ShortLink redirect-service")
cache = redis.Redis.from_url(REDIS_URL, decode_responses=True)

# Custom metrics
REDIRECTS = Counter("redirects_total", "Number of successful redirects.")
ERRORS = Counter("errors_total", "Number of failed redirect requests.", ["type"])
LATENCY = Histogram(
    "redirect_latency_seconds",
    "Time spent handling a redirect request.",
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0),
)
# Create the error series at 0 so dashboards and alerts see them from the start.
ERRORS.labels(type="not_found")
ERRORS.labels(type="redis")


@app.get("/metrics", include_in_schema=False)
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/{code}")
def redirect(code: str, request: Request):
    started = time.perf_counter()
    request_id = (request.headers.get("x-request-id") or uuid.uuid4().hex[:8])[:64]
    headers = {"X-Request-ID": request_id}
    try:
        target = cache.get(f"url:{code}")
        if target is None:
            ERRORS.labels(type="not_found").inc()
            log.warning("request_id=%s code=%s result=not_found", request_id, code)
            raise HTTPException(status_code=404, detail="short code not found", headers=headers)
        cache.xadd(
            STREAM_NAME,
            {
                "code": code,
                "ts": str(time.time()),
                "user_agent": request.headers.get("user-agent", ""),
            },
            maxlen=100000,
            approximate=True,
        )
        REDIRECTS.inc()
        log.info("request_id=%s code=%s result=redirect", request_id, code)
        return RedirectResponse(url=target, status_code=302, headers=headers)
    except redis.exceptions.RedisError:
        ERRORS.labels(type="redis").inc()
        log.exception("request_id=%s code=%s result=redis_error", request_id, code)
        raise HTTPException(status_code=503, detail="cache unavailable", headers=headers) from None
    finally:
        LATENCY.observe(time.perf_counter() - started)
