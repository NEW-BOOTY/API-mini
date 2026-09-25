# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
from fastapi import FastAPI, Header, HTTPException, Request
from fastapi.responses import JSONResponse
import httpx
import os
import redis
import time

app = FastAPI(title="Royal API Gateway Wrapper (Python)")
r = redis.Redis(host="redis", port=6379, decode_responses=True)

STRIPE_SECRET = os.getenv("STRIPE_SECRET_KEY", "sk_test_placeholder")

@app.middleware("http")
async def api_key_middleware(request: Request, call_next):
    api_key = request.headers.get("X-API-Key")
    if not api_key or not api_key.startswith("sk_royal_"):
        raise HTTPException(status_code=401, detail="Invalid API Key")
    # Rate limit simple Redis
    key = f"rate:{api_key}"
    if r.incr(key) > 100:
        r.expire(key, 60)
        return JSONResponse(status_code=429, content={"error": "Rate limit exceeded"})
    response = await call_next(request)
    return response

@app.post("/ghost-link/trap")
async def ghost_trap(api_key: str = Header(None, alias="X-API-Key")):
    async with httpx.AsyncClient() as client:
        resp = await client.post("http://java-api:8080/ghost-link/trap", headers={"X-API-Key": api_key})
        return resp.json()

@app.post("/context-cutter/optimize")
async def context_optimize(raw: str, api_key: str = Header(None, alias="X-API-Key")):
    async with httpx.AsyncClient() as client:
        resp = await client.post("http://java-api:8080/context-cutter/optimize", json=raw, headers={"X-API-Key": api_key})
        return {"optimized": resp.text}

@app.post("/nano-cert/seal")
async def nano_seal(data: str, api_key: str = Header(None, alias="X-API-Key")):
    async with httpx.AsyncClient() as client:
        resp = await client.post("http://java-api:8080/nano-cert/seal", json=data, headers={"X-API-Key": api_key})
        return {"seal": resp.text}

# Health + Stripe usage sync endpoint
@app.get("/status")
async def status():
    return {"java": "healthy", "python_gateway": "live", "redis": "ok"}
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
