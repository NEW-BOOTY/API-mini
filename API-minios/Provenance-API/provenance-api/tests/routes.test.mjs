/**
 * Provenance API — Route Integration Tests (offline, mock DB)
 * Copyright (c) 2025 Devin B. Royal. All Rights Reserved.
 *
 * Run: node --test tests/routes.test.mjs
 * (Requires Node.js v18+ built-in test runner)
 */
import { describe, it, before } from 'node:test';
import assert from 'node:assert/strict';

// ── in-memory DB mock ─────────────────────────────────────────────────────────
const artifacts = new Map();   // artifact_id -> { artifact_id, metadata, created_at }
const tokens    = new Map();   // artifact_id -> token
const brands    = new Map();   // artifact_id -> brand_name

const mockDb = {
  connect: async () => {
    const queries = [];
    const client = {
      query: async (sql, params = []) => {
        queries.push({ sql, params });
        return _executeQuery(sql, params);
      },
      release: () => {},
    };
    client.query = async (sql, params = []) => {
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      return _executeQuery(sql, params);
    };
    return client;
  },
  query: async (sql, params = []) => _executeQuery(sql, params),
};

function _executeQuery(sql, params) {
  const s = sql.replace(/\s+/g, ' ').trim().toUpperCase();

  // INSERT artifacts
  if (s.startsWith('INSERT INTO ARTIFACTS')) {
    const [id, meta] = params;
    if (!artifacts.has(id)) {
      artifacts.set(id, { artifact_id: id, metadata: meta, created_at: new Date().toISOString() });
    }
    return { rows: [] };
  }
  // INSERT provenance_tokens
  if (s.startsWith('INSERT INTO PROVENANCE_TOKENS')) {
    const [id, tok] = params;
    tokens.set(id, tok);
    return { rows: [] };
  }
  // INSERT brands
  if (s.startsWith('INSERT INTO BRANDS')) {
    const [id, brand] = params;
    brands.set(id, brand);
    return { rows: [] };
  }
  // SELECT token
  if (s.includes('SELECT TOKEN FROM PROVENANCE_TOKENS')) {
    const [id] = params;
    const tok = tokens.get(id);
    return { rows: tok ? [{ token: tok }] : [] };
  }
  // SELECT list
  if (s.includes('SELECT A.ARTIFACT_ID')) {
    const limit  = params[0] || 50;
    const offset = params[1] || 0;
    const rows = [...artifacts.values()]
      .slice(offset, offset + limit)
      .map(a => ({
        artifact_id: a.artifact_id,
        metadata: a.metadata,
        token: tokens.get(a.artifact_id) || null,
        brand_name: brands.get(a.artifact_id) || null,
      }));
    return { rows };
  }
  return { rows: [] };
}

// ── bootstrap Express app with mock DB ───────────────────────────────────────
import express from 'express';

// Patch require('..  /db') by injecting into module cache before loading routes
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);

const routesPath = new URL('../src/routes/index.js', import.meta.url).pathname;
// Inject mock DB into module resolution cache
require.cache[require.resolve('../src/db.js')] = { id: 'db', filename: 'db.js', loaded: true, exports: mockDb };

const routes = require(routesPath);

const app = express();
app.use(express.json());
app.use('/api', routes);

// ── test helpers ─────────────────────────────────────────────────────────────
async function request(method, path, body) {
  const { default: http } = await import('node:http');
  return new Promise((resolve, reject) => {
    const server = app.listen(0, () => {
      const port = server.address().port;
      const data = body ? JSON.stringify(body) : undefined;
      const opts = {
        hostname: '127.0.0.1',
        port,
        path,
        method,
        headers: {
          'Content-Type': 'application/json',
          ...(data ? { 'Content-Length': Buffer.byteLength(data) } : {}),
        },
      };
      const req = http.request(opts, (res) => {
        let raw = '';
        res.on('data', c => (raw += c));
        res.on('end', () => {
          server.close();
          try { resolve({ status: res.statusCode, body: JSON.parse(raw) }); }
          catch { resolve({ status: res.statusCode, body: raw }); }
        });
      });
      req.on('error', (e) => { server.close(); reject(e); });
      if (data) req.write(data);
      req.end();
    });
  });
}

// ── tests ─────────────────────────────────────────────────────────────────────
describe('Provenance API Routes', () => {
  before(() => {
    artifacts.clear();
    tokens.clear();
    brands.clear();
  });

  describe('POST /api/registerArtifact', () => {
    it('registers a new artifact and returns a token', async () => {
      const r = await request('POST', '/api/registerArtifact', {
        artifactId: 'test-artifact-001',
        metadata: { owner: 'Devin B. Royal', version: '1.0' },
      });
      assert.equal(r.status, 200);
      assert.equal(r.body.status, 'registered');
      assert.equal(r.body.artifactId, 'test-artifact-001');
      assert.ok(r.body.token.startsWith('prov-'));
    });

    it('rejects missing artifactId', async () => {
      const r = await request('POST', '/api/registerArtifact', { metadata: {} });
      assert.equal(r.status, 400);
    });

    it('rejects invalid artifactId characters', async () => {
      const r = await request('POST', '/api/registerArtifact', { artifactId: '<script>xss</script>' });
      assert.equal(r.status, 400);
    });

    it('rejects array metadata', async () => {
      const r = await request('POST', '/api/registerArtifact', {
        artifactId: 'valid-id',
        metadata: [1, 2, 3],
      });
      assert.equal(r.status, 400);
    });
  });

  describe('GET /api/verifyProvenance/:id', () => {
    it('returns valid=true for registered artifact', async () => {
      await request('POST', '/api/registerArtifact', { artifactId: 'verify-me' });
      const r = await request('GET', '/api/verifyProvenance/verify-me');
      assert.equal(r.status, 200);
      assert.equal(r.body.valid, true);
      assert.ok(r.body.token);
    });

    it('returns valid=false for unknown artifact', async () => {
      const r = await request('GET', '/api/verifyProvenance/does-not-exist');
      assert.equal(r.status, 200);
      assert.equal(r.body.valid, false);
    });

    it('rejects invalid artifactId', async () => {
      const r = await request('GET', '/api/verifyProvenance/%3Cscript%3E');
      assert.equal(r.status, 400);
    });
  });

  describe('POST /api/embedBrand', () => {
    it('embeds a brand on a registered artifact', async () => {
      await request('POST', '/api/registerArtifact', { artifactId: 'brand-artifact' });
      const r = await request('POST', '/api/embedBrand', {
        artifactId: 'brand-artifact',
        brand: 'JAVA1KIND™',
      });
      assert.equal(r.status, 200);
      assert.equal(r.body.status, 'brand embedded');
    });

    it('rejects empty brand', async () => {
      const r = await request('POST', '/api/embedBrand', { artifactId: 'x', brand: '' });
      assert.equal(r.status, 400);
    });

    it('rejects brand exceeding 128 chars', async () => {
      const r = await request('POST', '/api/embedBrand', {
        artifactId: 'x',
        brand: 'A'.repeat(129),
      });
      assert.equal(r.status, 400);
    });
  });

  describe('GET /api/listArtifacts', () => {
    it('returns paginated artifact list', async () => {
      const r = await request('GET', '/api/listArtifacts');
      assert.equal(r.status, 200);
      assert.ok(Array.isArray(r.body.artifacts));
      assert.ok(typeof r.body.count === 'number');
    });

    it('respects limit param', async () => {
      const r = await request('GET', '/api/listArtifacts?limit=1');
      assert.equal(r.status, 200);
      assert.equal(r.body.limit, 1);
      assert.ok(r.body.artifacts.length <= 1);
    });

    it('caps limit at 1000', async () => {
      const r = await request('GET', '/api/listArtifacts?limit=9999');
      assert.equal(r.status, 200);
      assert.equal(r.body.limit, 1000);
    });
  });
});
