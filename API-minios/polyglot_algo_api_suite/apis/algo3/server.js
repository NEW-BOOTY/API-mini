// Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
const express = require('express');
const { recommend } = require('../../algorithms/algo3_recommender/core');
const app = express();
app.use(express.json());

function checkLicense(req, res, next) {
  const key = req.headers['x-license-key'];
  const valid = (process.env.LICENSE_KEY || '').split(',');
  if (!valid.includes(key)) return res.status(401).json({error: "Invalid or missing LICENSE_KEY"});
  next();
}

app.post('/recommend', checkLicense, (req, res) => {
  const { user_vector, items, top_k } = req.body;
  const result = recommend(user_vector, items, top_k || 5);
  res.json({ recommendations: result });
});

app.listen(8003);
// End of file. © 2026 Devin B. Royal. All rights reserved.
