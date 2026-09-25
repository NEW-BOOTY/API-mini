// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

const http = require("http");

function licensed(req) {
  const key = req.headers["x-license-key"] || process.env.LICENSE_KEY || "";
  return key === "DEVIN-ROYAL-ENTERPRISE-2026" || key === "JAVA1KIND-MARKETPLACE-DEMO-KEY";
}

function recommend(payload) {
  const user = payload.user || {};
  const items = payload.items || [];
  const interests = new Set(user.interests || []);
  const seen = new Set(user.seen || []);
  const ranked = items.map(item => {
    const tags = item.tags || [];
    const overlap = tags.filter(t => interests.has(t)).length;
    const novelty = seen.has(item.id) ? -3 : 2;
    const quality = Number(item.quality || 0);
    const margin = Number(item.margin || 0);
    const score = overlap * 3.5 + quality * 1.7 + margin * 0.8 + novelty;
    return { id: item.id, score: Math.round(score * 10000) / 10000, reason: "interest_overlap_quality_margin_novelty" };
  }).sort((a, b) => b.score - a.score);
  return { algorithm: "SignalWeaveRecommendation", recommendations: ranked.slice(0, Number(payload.limit || 5)) };
}

function read(req, cb) {
  let body = "";
  req.on("data", chunk => body += chunk);
  req.on("end", () => cb(body ? JSON.parse(body) : {}));
}

if (process.argv.includes("serve")) {
  http.createServer((req, res) => {
    res.setHeader("Content-Type", "application/json");
    if (req.method !== "POST" || req.url !== "/v1/signal/recommend") {
      res.statusCode = 404;
      return res.end(JSON.stringify({ error: "not_found" }));
    }
    if (!licensed(req)) {
      res.statusCode = 401;
      return res.end(JSON.stringify({ error: "missing_or_invalid_license_key" }));
    }
    read(req, payload => res.end(JSON.stringify(recommend(payload), null, 2)));
  }).listen(8104, "127.0.0.1", () => console.log("Signal API http://127.0.0.1:8104/v1/signal/recommend"));
} else {
  read(process.stdin, payload => console.log(JSON.stringify(recommend(payload), null, 2)));
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
