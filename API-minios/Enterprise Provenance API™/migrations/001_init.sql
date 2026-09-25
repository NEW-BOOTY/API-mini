-- Provenance API Schema
-- Copyright (c) 2025 Devin B. Royal

CREATE TABLE IF NOT EXISTS artifacts (
    id SERIAL PRIMARY KEY,
    artifact_id VARCHAR(255) UNIQUE NOT NULL,
    metadata JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS provenance_tokens (
    id SERIAL PRIMARY KEY,
    artifact_id VARCHAR(255) REFERENCES artifacts(artifact_id) ON DELETE CASCADE,
    token VARCHAR(255) UNIQUE NOT NULL,
    issued_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS brands (
    id SERIAL PRIMARY KEY,
    artifact_id VARCHAR(255) REFERENCES artifacts(artifact_id) ON DELETE CASCADE,
    brand_name VARCHAR(255) NOT NULL,
    embedded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
