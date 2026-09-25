-- ---
-- Copyright © 2025 Devin B. Royal. All Rights Reserved.
-- Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
-- License: Proprietary. No redistribution without explicit permission.
-- ---
BEGIN;
CREATE TABLE IF NOT EXISTS migrations (
  id SERIAL PRIMARY KEY,
  name TEXT UNIQUE NOT NULL,
  applied_at TIMESTAMP NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS attestations (
  id SERIAL PRIMARY KEY,
  created TIMESTAMP NOT NULL DEFAULT NOW(),
  asset_id TEXT NOT NULL,
  decision TEXT NOT NULL,
  score DOUBLE PRECISION NOT NULL,
  components JSONB NOT NULL,
  actions JSONB NOT NULL,
  violations JSONB NOT NULL,
  attestation JSONB NOT NULL
);
CREATE TABLE IF NOT EXISTS scans (
  id SERIAL PRIMARY KEY,
  created TIMESTAMP NOT NULL DEFAULT NOW(),
  asset_id TEXT NOT NULL,
  context JSONB NOT NULL
);
INSERT INTO migrations (name) VALUES ('001_init') ON CONFLICT (name) DO NOTHING;
COMMIT;
