import os, sys, json
from datetime import datetime, timedelta, timezone
from typing import Any
import jwt
import uvicorn
from fastapi import FastAPI, Depends, HTTPException, Request, BackgroundTasks
from fastapi.middleware.cors import CORSMiddleware
from dotenv import load_dotenv
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.util import get_remote_address
from slowapi.errors import RateLimitExceeded
import hashlib

load_dotenv()
sys.path.append(os.path.join(os.path.dirname(__file__), '..', 'quantum_engine'))
from quantum_simulator import run_shor, run_grover, run_qft
from models import SessionLocal, User, Job as JobModel

app = FastAPI(title="Quantum SaaS Platform API v3.0")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_credentials=True, allow_methods=["*"], allow_headers=["*"])
limiter = Limiter(key_func=get_remote_address)
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

SECRET_KEY = os.getenv("JWT_SECRET")
ALGORITHM = os.getenv("JWT_ALGORITHM", "HS256")
ACCESS_TOKEN_EXPIRE_MINUTES = 60

def hash_pass(pwd: str) -> str:
    return hashlib.sha256(pwd.encode()).hexdigest()

def create_token(data: dict):
    expire = datetime.now(timezone.utc) + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode = data.copy()
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)

def get_current_user(request: Request):
    token = request.headers.get("Authorization", "").replace("Bearer ", "")
    if not token:
        raise HTTPException(401, "Missing token")
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        username = payload.get("sub")
        if not username:
            raise HTTPException(401)
        db = SessionLocal()
        user = db.query(User).filter(User.username == username).first()
        db.close()
        if not user:
            raise HTTPException(401)
        return user
    except jwt.PyJWTError:
        raise HTTPException(401, "Invalid token")

@app.post("/api/v1/auth/login")
@limiter.limit("10/minute")
async def login(request: Request, username: str, password: str):
    db = SessionLocal()
    user = db.query(User).filter(User.username == username).first()
    db.close()
    if not user or user.password_hash != hash_pass(password):
        raise HTTPException(401, "Invalid credentials")
    token = create_token({"sub": username, "role": user.role})
    return {"access_token": token, "token_type": "bearer"}

@app.get("/api/v1/health")
async def health():
    return {"status": "healthy", "version": "3.0.0-MVP", "quantum_engine": "operational"}

@app.post("/api/v1/quantum/jobs")
@limiter.limit("30/minute")
async def create_job(request: Request, algorithm: str, params: Any = None,
                     user: User = Depends(get_current_user), background_tasks: BackgroundTasks = None):
    db = SessionLocal()
    if params is None:
        params = {}
    job = JobModel(user=user.username, algorithm=algorithm, params=params)
    db.add(job)
    db.commit()
    job_id = job.id
    db.close()
    background_tasks.add_task(execute_quantum_job, job_id, algorithm, params, user.username)
    return {"job_id": job_id, "status": "queued"}

def execute_quantum_job(job_id, algorithm, params, username):
    db = SessionLocal()
    job = db.query(JobModel).filter(JobModel.id == job_id).first()
    job.status = "running"
    db.commit()
    try:
        if algorithm == "grover":
            res = run_grover(params.get("num_qubits", 3), params.get("marked_index", 5))
        elif algorithm == "shor":
            res = run_shor(params.get("N", 15))
        elif algorithm == "qft":
            res = run_qft(params.get("num_qubits", 4))
        else:
            res = {"error": "Unknown algorithm"}
        job.result = res
        job.status = "completed"
        user = db.query(User).filter(User.username == username).first()
        if user:
            user.credits -= 1
    except Exception as e:
        job.status = "failed"
        job.result = {"error": str(e)}
    db.commit()
    db.close()

@app.get("/api/v1/quantum/jobs/{job_id}")
async def get_job(job_id: str, user: User = Depends(get_current_user)):
    db = SessionLocal()
    job = db.query(JobModel).filter(JobModel.id == job_id, JobModel.user == user.username).first()
    db.close()
    if not job:
        raise HTTPException(404, "Job not found")
    return {"job_id": job.id, "status": job.status, "result": job.result,
            "created_at": job.created_at.isoformat()}

@app.get("/api/v1/billing/credits")
async def get_credits(user: User = Depends(get_current_user)):
    return {"credits": user.credits}

@app.post("/api/v1/billing/purchase")
async def purchase_credits(amount: int, user: User = Depends(get_current_user)):
    db = SessionLocal()
    db_user = db.query(User).filter(User.username == user.username).first()
    db_user.credits += amount
    db.commit()
    db.close()
    return {"credits": db_user.credits}

if __name__ == "__main__":
    db = SessionLocal()
    if not db.query(User).filter(User.username == "admin").first():
        db.add(User(username="admin", password_hash=os.getenv("ADMIN_PASS_HASH"), credits=9999, role="admin"))
        db.commit()
    db.close()
    uvicorn.run(app, host="0.0.0.0", port=8000)
