// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

const http = require('http');

if (process.env.LICENSE_KEY !== 'DEVIN-ROYAL-PRO-2026-VALID') {
  console.error('License required');
  process.exit(1);
}

const server = http.createServer((req, res) => {
  if (req.method === 'POST' && req.url === '/recommend') {
    let body = '';
    req.on('data', chunk => body += chunk);
    req.on('end', () => {
      const input = JSON.parse(body);
      const { recommend } = require('../algorithms/recommender/recommender.js');
      const result = recommend(input.items, input.profile);
      res.writeHead(200, {'Content-Type': 'application/json'});
      res.end(JSON.stringify(result));
    });
  }
});

server.listen(8083, () => console.log('Recommender API on http://localhost:8083'));
End of file. © 2026 Devin B. Royal. All rights reserved.
