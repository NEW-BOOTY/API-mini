# Copyright © Devin B. Royal. All Rights Reserved.
from fastapi import FastAPI, Header, HTTPException, Request
import httpx
import os
import redis
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = FastAPI(title="Royal API Gateway")
redis_client = redis.Redis(host=os.getenv("REDIS_HOST", "localhost"), port=int(os.getenv("REDIS_PORT", 6379)), decode_responses=True)
JAVA_API_URL = os.getenv("JAVA_API_URL", "http://localhost:8080")

@app.middleware("http")
async def api_key_middleware(request: Request, call_next):
    if request.url.path in ["/health", "/docs", "/openapi.json"]:
        return await call_next(request)
    
    api_key = request.headers.get("X-API-Key")
    if not api_key or not api_key.startswith("sk_royal_"):
        raise HTTPException(status_code=401, detail="Invalid API key")
    
    try:
        rate_key = f"rate:{api_key}"
        count = redis_client.incr(rate_key)
        if count == 1:
            redis_client.expire(rate_key, 60)
        if count > 100:
            raise HTTPException(status_code=429, detail="Rate limit exceeded")
    except HTTPException:
        raise
    except Exception as e:
        logger.warning(f"Rate limiting error: {e}")
    
    response = await call_next(request)
    return response

@app.post("/api/ghost-link/trap")
async def ghost_link_trap(request: Request):
    api_key = request.headers.get("X-API-Key")
    async with httpx.AsyncClient() as client:
        resp = await client.post(f"{JAVA_API_URL}/api/ghost-link/trap", headers={"X-API-Key": api_key}, timeout=10)
        return resp.json()

@app.post("/api/context-cutter/optimize")
async def context_cutter_optimize(request: Request):
    api_key = request.headers.get("X-API-Key")
    body = await request.body()
    async with httpx.AsyncClient() as client:
        resp = await client.post(f"{JAVA_API_URL}/api/context-cutter/optimize", headers={"X-API-Key": api_key, "Content-Type": "text/plain"}, content=body, timeout=10)
        return resp.json()

@app.post("/api/nano-cert/seal")
async def nano_cert_seal(request: Request):
    api_key = request.headers.get("X-API-Key")
    body = await request.body()
    async with httpx.AsyncClient() as client:
        resp = await client.post(f"{JAVA_API_URL}/api/nano-cert/seal", headers={"X-API-Key": api_key, "Content-Type": "text/plain"}, content=body, timeout=10)
        return resp.json()

@app.get("/health")
async def health():
    return {"status": "healthy"}
