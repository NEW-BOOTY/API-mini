/**
 * Provenance API Routes — Production-hardened
 * Copyright (c) 2025 Devin B. Royal. All Rights Reserved.
 *
 * Fixes applied vs original:
 *   - registerArtifact wrapped in transaction (atomic: artifact + token)
 *   - listArtifacts paginated (limit/offset, max 1000)
 *   - Input validation: artifactId length and character whitelist
 *   - Metadata validated as object (not arbitrary type)
 *   - Structured error logging with request context
 *   - Graceful pool error does not expose internals
 */
'use strict';

const express = require('express');
const router = express.Router();
const db = require('../db');

// ── helpers ──────────────────────────────────────────────────────────────────
const ARTIFACT_ID_RE = /^[a-zA-Z0-9_\-.:@/]{1,256}$/;

function validateArtifactId(id) {
  if (typeof id !== 'string' || !ARTIFACT_ID_RE.test(id)) {
    return 'artifactId must be a 1–256 character string containing only [a-zA-Z0-9_\\-.:@/]';
  }
  return null;
}

function safeError(err, req) {
  const msg = `[provenance-api] ${req.method} ${req.path} — ${err.message}`;
  console.error(msg);
}

// ── POST /registerArtifact ────────────────────────────────────────────────────
router.post('/registerArtifact', async (req, res) => {
  const { artifactId, metadata } = req.body || {};

  const idErr = validateArtifactId(artifactId);
  if (idErr) return res.status(400).json({ error: idErr });

  if (metadata !== undefined && (typeof metadata !== 'object' || Array.isArray(metadata))) {
    return res.status(400).json({ error: 'metadata must be a JSON object when provided' });
  }

  const client = await db.connect();
  try {
    await client.query('BEGIN');

    await client.query(
      'INSERT INTO artifacts (artifact_id, metadata) VALUES ($1, $2) ON CONFLICT (artifact_id) DO NOTHING',
      [artifactId, metadata || {}]
    );

    const token = `prov-${Date.now()}-${artifactId}`;
    await client.query(
      'INSERT INTO provenance_tokens (artifact_id, token) VALUES ($1, $2)',
      [artifactId, token]
    );

    await client.query('COMMIT');
    res.json({ status: 'registered', artifactId, token });
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    safeError(err, req);
    res.status(500).json({ error: 'Registration failed' });
  } finally {
    client.release();
  }
});

// ── GET /verifyProvenance/:id ─────────────────────────────────────────────────
router.get('/verifyProvenance/:id', async (req, res) => {
  const { id } = req.params;

  const idErr = validateArtifactId(id);
  if (idErr) return res.status(400).json({ error: idErr });

  try {
    const result = await db.query(
      'SELECT token FROM provenance_tokens WHERE artifact_id = $1 ORDER BY created_at DESC LIMIT 1',
      [id]
    );
    if (result.rows.length === 0) {
      return res.json({ artifactId: id, valid: false });
    }
    res.json({ artifactId: id, valid: true, token: result.rows[0].token });
  } catch (err) {
    safeError(err, req);
    res.status(500).json({ error: 'Verification failed' });
  }
});

// ── POST /embedBrand ──────────────────────────────────────────────────────────
router.post('/embedBrand', async (req, res) => {
  const { artifactId, brand } = req.body || {};

  const idErr = validateArtifactId(artifactId);
  if (idErr) return res.status(400).json({ error: idErr });

  if (typeof brand !== 'string' || brand.trim().length === 0 || brand.length > 128) {
    return res.status(400).json({ error: 'brand must be a non-empty string ≤128 characters' });
  }

  try {
    await db.query(
      'INSERT INTO brands (artifact_id, brand_name) VALUES ($1, $2)',
      [artifactId, brand.trim()]
    );
    res.json({ artifactId, brand: brand.trim(), status: 'brand embedded' });
  } catch (err) {
    safeError(err, req);
    res.status(500).json({ error: 'Brand embedding failed' });
  }
});

// ── GET /listArtifacts ─────────────────────────────────────────────────────────
// Query params: limit (default 50, max 1000), offset (default 0)
router.get('/listArtifacts', async (req, res) => {
  const rawLimit  = parseInt(req.query.limit,  10) || 50;
  const rawOffset = parseInt(req.query.offset, 10) || 0;
  const limit  = Math.min(Math.max(1, rawLimit),  1000);
  const offset = Math.max(0, rawOffset);

  try {
    const result = await db.query(
      `SELECT a.artifact_id,
              a.metadata,
              pt.token,
              b.brand_name
       FROM artifacts a
       LEFT JOIN provenance_tokens pt ON a.artifact_id = pt.artifact_id
       LEFT JOIN brands b ON a.artifact_id = b.artifact_id
       ORDER BY a.created_at DESC
       LIMIT $1 OFFSET $2`,
      [limit, offset]
    );
    res.json({ limit, offset, count: result.rows.length, artifacts: result.rows });
  } catch (err) {
    safeError(err, req);
    res.status(500).json({ error: 'List failed' });
  }
});

module.exports = router;
