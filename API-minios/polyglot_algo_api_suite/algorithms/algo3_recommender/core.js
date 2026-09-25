// Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
function cosineSim(a, b) {
  const dot = a.reduce((sum, ai, i) => sum + ai * b[i], 0);
  const magA = Math.sqrt(a.reduce((sum, ai) => sum + ai * ai, 0));
  const magB = Math.sqrt(b.reduce((sum, bi) => sum + bi * bi, 0));
  return magA && magB? dot / (magA * magB) : 0;
}

function recommend(userVec, itemVecs, topK = 5) {
  const scores = itemVecs.map((item, idx) => ({
    id: item.id,
    score: cosineSim(userVec, item.vector),
    reason: `Shares ${item.tags.filter(t => t).length} tag dimensions with user profile`
  }));
  return scores.sort((a, b) => b.score - a.score).slice(0, topK);
}

module.exports = { recommend };
// End of file. © 2026 Devin B. Royal. All rights reserved.
