// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

declare const require: any;
declare const process: any;

const fs = require("fs");

type Profile = { interests: string[]; viewed?: string[]; weights?: Record<string, number> };
type Item = { id: string; title: string; tags: string[]; quality?: number; freshness_days?: number; popularity?: number };

function score(profile: Profile, item: Item): { score: number; reasons: string[] } {
  const interests = new Set((profile.interests || []).map((x) => x.toLowerCase()));
  const viewed = new Set((profile.viewed || []).map((x) => x.toLowerCase()));
  const weights = profile.weights || {};
  let total = 0;
  const reasons: string[] = [];
  for (const tag of item.tags || []) {
    const t = tag.toLowerCase();
    if (interests.has(t)) {
      const w = Number(weights[t] || 1.0);
      total += 4 * w;
      reasons.push(`interest:${t}`);
    }
  }
  const quality = Number(item.quality ?? 0.5);
  const popularity = Number(item.popularity ?? 0.5);
  const freshness = Math.max(0, 1 - Number(item.freshness_days ?? 30) / 180);
  total += quality * 2.5 + popularity * 1.2 + freshness * 1.5;
  if (viewed.has(item.id.toLowerCase())) {
    total -= 5;
    reasons.push("seen_penalty");
  }
  return { score: Math.round(Math.max(0, total) * 1000) / 1000, reasons };
}

function main(argv: string[]) {
  const inputIdx = argv.indexOf("--input");
  const topIdx = argv.indexOf("--top");
  if (argv.includes("--help") || inputIdx < 0 || inputIdx + 1 >= argv.length) {
    console.log("Usage: rec_signal --input recommendations.json [--top 5]\nJSON: {profile:{interests,viewed,weights},items:[{id,title,tags,quality,freshness_days,popularity}]}");
    process.exit(argv.includes("--help") ? 0 : 2);
  }
  const top = topIdx >= 0 ? Number(argv[topIdx + 1]) : 5;
  const raw = JSON.parse(fs.readFileSync(argv[inputIdx + 1], "utf8"));
  const profile: Profile = raw.profile || { interests: [] };
  const ranked = (raw.items || []).map((item: Item) => ({ ...item, ...score(profile, item) }))
    .sort((a: any, b: any) => b.score - a.score || String(a.id).localeCompare(String(b.id)))
    .slice(0, top);
  console.log(JSON.stringify({ algorithm: "rec_signal", recommendations: ranked }, null, 2));
}

main(process.argv.slice(2));

// End of file. © 2026 Devin B. Royal. All rights reserved.
