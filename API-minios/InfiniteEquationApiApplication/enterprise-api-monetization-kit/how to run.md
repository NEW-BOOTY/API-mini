Here's exactly how to run the enterprise API you generated with the bootstrapper.
Step 1: Run the Bootstrapper (if you haven't already)
Open your terminal in the folder containing enterprise-api-bootstrapper.sh and run one of these (replace 1, 2, or 3 with the API you want):
Bash# Full setup (recommended first time)
./enterprise-api-bootstrapper.sh --api=1 --bootstrap --heal --generate --compile --audit

# Or choose your API:
# --api=1   → AIFC (AI Forensics Compliance)
# --api=2   → DEVM (Digital Evidence Vault & Monetization)
# --api=3   → MASGOV (Multi-Agent System Governance)
This will:

Detect your OS and install Java 21 + Maven + Python 3.12 if missing
Create the full project folder (devin-enterprise-aifc-api, etc.)
Generate all Java + Python source code
Compile everything

Step 2: Navigate into the generated project
Bashcd devin-enterprise-aifc-api    # (or devm / masgov depending on which you chose)
Step 3: Run the Java Spring Boot version (recommended for production/enterprise)
Bashcd java
mvn spring-boot:run

The API will start on http://localhost:8080
Health check: Open your browser or run curl http://localhost:8080/v1/health
Main endpoint example (for AIFC): POST http://localhost:8080/v1/audit-model

Alternative (after building JAR):
Bashmvn clean package
java -jar target/devin-enterprise-*-1.0.0-SNAPSHOT.jar
Step 4: Run the Python FastAPI version (great for quick testing / lighter footprint)
Open a new terminal (so both can run at the same time if you want):
Bashcd ../python
python3 -m venv venv          # create virtual environment (first time only)
source venv/bin/activate      # On macOS/Linux
# On Windows: venv\Scripts\activate

pip install -r requirements.txt
uvicorn src.main:app --host 0.0.0.0 --port 8000 --reload

The API will start on http://localhost:8000
Health check: curl http://localhost:8000/v1/health
Same endpoints as the Java version (e.g. /v1/audit-model, /v1/evidence, etc.)

Quick Test Commands (once running)
Bash# Test health
curl http://localhost:8080/v1/health     # Java
curl http://localhost:8000/v1/health     # Python

# Example POST (replace with your actual payload)
curl -X POST http://localhost:8080/v1/audit-model \
  -H "Content-Type: application/json" \
  -d '{"model": "example-ai-model", "action": "audit"}'
Running Both at the Same Time (Java + Python)
Just use two separate terminals:

One for the Java version (port 8080)
One for the Python version (port 8000)

They are independent implementations of the same API — perfect for comparing performance or choosing one for production.
Self-Healing / Rebuilding Anytime
If anything breaks or you want to regenerate:
Bashcd ..   # back to the bootstrap folder
./enterprise-api-bootstrapper.sh --api=1 --heal --generate --compile
Next Steps for Monetization / Production

Add your Stripe keys in the controller/service for paid endpoints.
Implement the JWT filter (the stub is already there in security/).
Deploy the Java JAR to any cloud (AWS, GCP, Azure, or even a VPS).
For Python, use Docker + Uvicorn/Gunicorn in production.