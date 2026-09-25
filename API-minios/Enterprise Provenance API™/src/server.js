/**
 * Provenance API Server
 * Copyright (c) 2025 Devin B. Royal
 */
const express = require('express');
const bodyParser = require('body-parser');
const path = require('path');
const routes = require('./routes');

const app = express();
app.use(bodyParser.json());

// Serve landing page at /
app.get('/', (req, res) => {
  res.sendFile(path.join(__dirname, 'index.html'));
});

app.use('/api', routes);

const PORT = process.env.PORT || 8080;
app.listen(PORT, () => {
  console.log(`✅ Provenance API running on port ${PORT}`);
});
