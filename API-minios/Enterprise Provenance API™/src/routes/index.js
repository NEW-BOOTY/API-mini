/**
 * Provenance API Routes with DB persistence
 * Copyright (c) 2025 Devin B. Royal
 */
const express = require('express');
const router = express.Router();
const db = require('../db');

// Register artifact
router.post('/registerArtifact', async (req, res) => {
  const { artifactId, metadata } = req.body;
  if (!artifactId) return res.status(400).json({ error: "artifactId required" });

  try {
    await db.query(
      'INSERT INTO artifacts (artifact_id, metadata) VALUES ($1, $2) ON CONFLICT (artifact_id) DO NOTHING',
      [artifactId, metadata || {}]
    );
    const token = `prov-${Date.now()}-${artifactId}`;
    await db.query(
      'INSERT INTO provenance_tokens (artifact_id, token) VALUES ($1, $2)',
      [artifactId, token]
    );
    res.json({ status: "registered", artifactId, token });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Database error" });
  }
});

// Verify provenance
router.get('/verifyProvenance/:id', async (req, res) => {
  const { id } = req.params;
  try {
    const result = await db.query(
      'SELECT token FROM provenance_tokens WHERE artifact_id = $1',
      [id]
    );
    if (result.rows.length === 0) {
      return res.json({ artifactId: id, valid: false });
    }
    res.json({ artifactId: id, valid: true, token: result.rows[0].token });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Database error" });
  }
});

// Embed brand
router.post('/embedBrand', async (req, res) => {
  const { artifactId, brand } = req.body;
  if (!artifactId || !brand) return res.status(400).json({ error: "artifactId and brand required" });

  try {
    await db.query(
      'INSERT INTO brands (artifact_id, brand_name) VALUES ($1, $2)',
      [artifactId, brand]
    );
    res.json({ artifactId, brand, status: "brand embedded" });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Database error" });
  }
});

// List all artifacts with provenance and brand info
router.get('/listArtifacts', async (req, res) => {
  try {
    const result = await db.query(`
      SELECT a.artifact_id,
             a.metadata,
             pt.token,
             b.brand_name
      FROM artifacts a
      LEFT JOIN provenance_tokens pt ON a.artifact_id = pt.artifact_id
      LEFT JOIN brands b ON a.artifact_id = b.artifact_id
      ORDER BY a.created_at DESC
    `);

    res.json(result.rows);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Database error" });
  }
});

module.exports = router;
