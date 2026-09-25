#!/bin/bash
set -e
cd "$(dirname "$0")"
source .quantum_venv/bin/activate

echo "Starting Quantum SaaS MVP..."

# Start Redis if not running
if ! redis-cli ping &>/dev/null; then
    redis-server --daemonize yes
fi

# Start Python backend
cd python_backend
python main.py > ../logs/python.log 2>&1 &
PY_PID=$!
echo "Python API: http://localhost:8000 (PID $PY_PID)"

# Start Java backend
cd ../java_backend
mvn -q spring-boot:run > ../logs/java.log 2>&1 &
JAVA_PID=$!
echo "Java API: http://localhost:8080 (PID $JAVA_PID)"

# Dashboard
cd ../dashboard
python3 -m http.server 3000 > ../logs/dashboard.log 2>&1 &
DASH_PID=$!
echo "Dashboard: http://localhost:3000 (PID $DASH_PID)"

# RQ worker (one)
cd ../cluster
bash worker.sh > ../logs/worker.log 2>&1 &
WORKER_PID=$!
echo "Worker started (PID $WORKER_PID)"

echo ""
echo "All services online. Admin credentials are in config/app.env"
echo "Press Ctrl+C to stop."
wait
