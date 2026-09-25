-- =========================================================
-- Copyright © 2026 Devin B. Royal.
-- All Rights Reserved.
-- =========================================================

BEGIN;

-- =========================================================
-- API KEYS
-- =========================================================
CREATE TABLE IF NOT EXISTS api_keys (
    id SERIAL PRIMARY KEY,
    key TEXT UNIQUE NOT NULL,
    customer_id TEXT NOT NULL,
    active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_api_keys_key ON api_keys(key);

-- =========================================================
-- USAGE EVENTS
-- =========================================================
CREATE TABLE IF NOT EXISTS usage_events (
    id BIGSERIAL PRIMARY KEY,
    api_key TEXT NOT NULL,
    feature TEXT NOT NULL,
    units INT NOT NULL DEFAULT 1,
    trace_id TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT fk_usage_api_key
        FOREIGN KEY(api_key)
        REFERENCES api_keys(key)
        ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_usage_api_key ON usage_events(api_key);
CREATE INDEX IF NOT EXISTS idx_usage_created_at ON usage_events(created_at);

-- =========================================================
-- NANO CERTS
-- =========================================================
CREATE TABLE IF NOT EXISTS nano_certs (
    id SERIAL PRIMARY KEY,
    seal_id TEXT UNIQUE NOT NULL,
    api_key TEXT NOT NULL,
    seal_signature TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    expires_at TIMESTAMPTZ DEFAULT (NOW() + INTERVAL '24 hours'),
    CONSTRAINT fk_cert_api_key
        FOREIGN KEY(api_key)
        REFERENCES api_keys(key)
        ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_nano_certs_api_key ON nano_certs(api_key);

-- =========================================================
-- SEED DATA
-- =========================================================
INSERT INTO api_keys (key, customer_id, active)
VALUES ('sk_royal_test_local_dev_12345', 'cust_test_local', true)
ON CONFLICT (key) DO NOTHING;

COMMIT;

-- =========================================================
-- Copyright © 2026 Devin B. Royal.
-- All Rights Reserved.
-- =========================================================