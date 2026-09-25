// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

function cosineSimilarity(vec1, vec2) {
  let dot = 0, mag1 = 0, mag2 = 0;
  for (let i = 0; i < vec1.length; i++) {
    dot += vec1[i] * vec2[i];
    mag1 += vec1[i] ** 2;
    mag2 += vec2[i] ** 2;
  }
  return dot / (Math.sqrt(mag1) * Math.sqrt(mag2) || 1);
}

function recommend(items, userProfile) {
  const scored = items.map(item => ({
    ...item,
    score: cosineSimilarity(item.features || [], userProfile)
  }));
  scored.sort((a, b) => b.score - a.score);
  return { recommendations: scored.slice(0, 5), timestamp: new Date().toISOString() };
}

if (require.main === module) {
  const input = JSON.parse(require('fs').readFileSync(0, 'utf-8'));
  console.log(JSON.stringify(recommend(input.items || [], input.profile || [])));
}
End of file. © 2026 Devin B. Royal. All rights reserved.
