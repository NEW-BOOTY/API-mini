#!/bin/bash
# =====================================================================
# Provenance API Bootstrapper
# Copyright (c) 2025 Devin B. Royal. All Rights Reserved.
# Licensed for original use and deployment only.
# =====================================================================
# Description:
#   This script scaffolds the Provenance API project, including
#   directories, configs, source files, Docker deployment, and helper scripts.
# =====================================================================

set -euo pipefail

PROJECT_NAME="provenance-api"
BASE_DIR="$PWD/$PROJECT_NAME"

echo "🚀 Bootstrapping $PROJECT_NAME at $BASE_DIR"

# --- Directory structure ---
mkdir -p $BASE_DIR/{src/routes,tests,docs,config,scripts,deploy}

# --- Core files ---
cat > $BASE_DIR/README.md <<'EOF'
# Provenance API
An API for embedding originality, ownership, and brand provenance into digital artifacts.

## Copyright
(c) 2025 Devin B. Royal. All Rights Reserved.
EOF

cat > $BASE_DIR/config/app.env <<'EOF'
PORT=8080
DB_URL=postgres://provenance:password@localhost:5432/provenance
JWT_SECRET=supersecretkey
EOF

# --- Node.js Express server ---
cat > $BASE_DIR/src/server.js <<'EOF'
/**
 * Provenance API Server
 * Copyright (c) 2025 Devin B. Royal
 */
const express = require('express');
const bodyParser = require('body-parser');
const routes = require('./routes');

const app = express();
app.use(bodyParser.json());

app.use('/api', routes);

const PORT = process.env.PORT || 8080;
app.listen(PORT, () => {
  console.log(`✅ Provenance API running on port ${PORT}`);
});
EOF

# --- Routes ---
cat > $BASE_DIR/src/routes/index.js <<'EOF'
/**
 * Provenance API Routes
 * Copyright (c) 2025 Devin B. Royal
 */
const express = require('express');
const router = express.Router();

// Register artifact
router.post('/registerArtifact', (req, res) => {
  const { artifactId, metadata } = req.body;
  if (!artifactId) return res.status(400).json({ error: "artifactId required" });
  res.json({ status: "registered", artifactId, token: "prov-token-123" });
});

// Verify provenance
router.get('/verifyProvenance/:id', (req, res) => {
  const { id } = req.params;
  res.json({ artifactId: id, valid: true, brand: "M3hl@n!" });
});

// Embed brand
router.post('/embedBrand', (req, res) => {
  const { artifactId, brand } = req.body;
  if (!artifactId || !brand) return res.status(400).json({ error: "artifactId and brand required" });
  res.json({ artifactId, brand, status: "brand embedded" });
});

module.exports = router;
EOF

# --- Package.json ---
cat > $BASE_DIR/package.json <<'EOF'
{
  "name": "provenance-api",
  "version": "1.0.0",
  "main": "src/server.js",
  "scripts": {
    "start": "node src/server.js",
    "test": "echo \"No tests yet\""
  },
  "dependencies": {
    "express": "^4.18.2",
    "body-parser": "^1.20.2"
  }
}
EOF

# --- Dockerfile ---
cat > $BASE_DIR/deploy/Dockerfile <<'EOF'
# Provenance API Dockerfile
# Copyright (c) 2025 Devin B. Royal
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install --production
COPY . .
EXPOSE 8080
CMD ["npm", "start"]
EOF

# --- Docker Compose ---
cat > $BASE_DIR/deploy/docker-compose.yml <<'EOF'
# Provenance API Docker Compose
# Copyright (c) 2025 Devin B. Royal
version: '3.8'
services:
  api:
    build: .
    ports:
      - "8080:8080"
    environment:
      - PORT=8080
      - DB_URL=postgres://provenance:password@db:5432/provenance
      - JWT_SECRET=supersecretkey
    depends_on:
      - db
  db:
    image: postgres:15
    environment:
      POSTGRES_USER=provenance
      POSTGRES_PASSWORD=password
      POSTGRES_DB=provenance
    ports:
      - "5432:5432"
EOF

# --- Helper scripts ---
cat > $BASE_DIR/scripts/dev.sh <<'EOF'
#!/bin/bash
# Run API locally
# Copyright (c) 2025 Devin B. Royal
npm install
npm start
EOF
chmod +x $BASE_DIR/scripts/dev.sh

cat > $BASE_DIR/scripts/deploy.sh <<'EOF'
#!/bin/bash
# Deploy API with Docker Compose
# Copyright (c) 2025 Devin B. Royal
docker-compose -f deploy/docker-compose.yml up --build -d
EOF
chmod +x $BASE_DIR/scripts/deploy.sh

echo "✅ Project scaffolded successfully!"
echo "Next steps:"
echo "1. cd $PROJECT_NAME"
echo "2. ./scripts/dev.sh   # run locally"
echo "3. ./scripts/deploy.sh # deploy with Docker"
