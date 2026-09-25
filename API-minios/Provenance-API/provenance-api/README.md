# Provenance API
An API for embedding originality, ownership, and brand provenance into digital artifacts.

## Copyright
(c) 2025 Devin B. Royal. All Rights Reserved.

---

## 🚀 Getting Started

### 1. Clean up hidden macOS files
If you’re working on macOS, remove hidden metadata files that can break Docker builds:
```bash
find . -name '._*' -delete
find . -name '.DS_Store' -delete
Add a .dockerignore file in the project root:
Code
._*
.DS_Store
node_modules
2. Build and start the API
From the project root:
bash
docker-compose -f deploy/docker-compose.yml up --build -d
This will:
Build the API container
Start Postgres
Run migrations (001_init.sql) to create tables
3. Verify the API is running
Check logs:
bash
docker logs deploy-api-1
You should see:
Code
✅ Provenance API running on port 8080
🔎 API Endpoints
Register an artifact
bash
curl -X POST http://localhost:8080/api/registerArtifact \
  -H "Content-Type: application/json" \
  -d '{"artifactId":"123","metadata":{"author":"Devin","title":"Original Build"}}'
Verify provenance
bash
curl http://localhost:8080/api/verifyProvenance/123
Embed a brand
bash
curl -X POST http://localhost:8080/api/embedBrand \
  -H "Content-Type: application/json" \
  -d '{"artifactId":"123","brand":"M3hl@n!"}'
List all artifacts
bash
curl http://localhost:8080/api/listArtifacts
📊 Inspect the Database Directly
Open a shell into the Postgres container:
bash
docker exec -it deploy-db-1 psql -U provenance -d provenance
Run queries:
sql
SELECT * FROM artifacts;
SELECT * FROM provenance_tokens;
SELECT * FROM brands;
✅ Summary
Clean hidden files (._*, .DS_Store)
Build and run with Docker Compose

find . -name '._*' -delete
find . -name '.DS_Store' -delete

Use curl commands to interact with endpoints
Inspect DB directly with psql