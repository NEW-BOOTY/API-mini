/**
 * Provenance API Database Connector
 * Copyright (c) 2025 Devin B. Royal
 */
const { Pool } = require('pg');

const pool = new Pool({
  connectionString: process.env.DB_URL
});

module.exports = pool;
