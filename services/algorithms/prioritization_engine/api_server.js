// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

const express = require('express');
const { prioritizeTasks } = require('./prioritizer');
const fs = require('fs');
const path = require('path');

const app = express();
app.use(express.json());

const LICENSE_FILE = path.join(process.env.SUITE_ROOT || '.', 'config', 'license.key');

function checkLicense(req, res, next) {
  const key = req.headers['license-key'] || process.env.LICENSE_KEY || '';
  if (!key) return res.status(403).json({ error: 'Missing LICENSE_KEY' });
  try {
    const valid = fs.readFileSync(LICENSE_FILE, 'utf8').trim();
    if (key !== valid) return res.status(403).json({ error: 'Invalid license key' });
  } catch (e) {
    return res.status(500).json({ error: 'License file not found' });
  }
  next();
}

app.use(checkLicense);
app.get('/health', (req, res) => res.json({ status: 'healthy' }));

app.post('/prioritize', (req, res) => {
  try {
    const tasks = req.body;
    const result = prioritizeTasks(tasks);
    res.json(result);
  } catch (e) {
    res.status(400).json({ error: e.message });
  }
});

const port = process.env.PORT || 5002;
app.listen(port, () => console.log(`Prioritization API listening on port ${port}`));

// End of file. © 2026 Devin B. Royal. All rights reserved.
