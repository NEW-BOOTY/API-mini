// Copyright (c) 2026, Devin B. Royal. All rights reserved.

// Reads local report JSON files and renders them. No build step required
// to view — see web/src/main.js for the compiled-equivalent plain JS that
// index.html actually loads (kept in sync by hand for zero-build local use;
// a real TS build pipeline can replace main.js with tsc output later).
interface ReportSummary {
  name: string;
  status?: string;
}

async function loadReports(): Promise<void> {
  const container = document.getElementById("reports");
  if (!container) return;
  const knownReports = [
    "reality_simulation_report.json",
    "civilization_simulation_report.json",
    "intelligence_plan_report.json",
    "compute_plan_report.json",
    "trust_score_report.json",
    "knowledge_lineage_report.json",
    "final_proof_report.json",
  ];
  for (const name of knownReports) {
    try {
      const res = await fetch(`../../reports/${name}`);
      if (!res.ok) continue;
      const data = await res.json();
      const div = document.createElement("div");
      div.className = "card";
      div.innerHTML = `<h3>${name}</h3><pre>${JSON.stringify(data, null, 2).slice(0, 2000)}</pre>`;
      container.appendChild(div);
    } catch (e) {
      // report not present yet — skip silently, this is expected before first run
    }
  }
}

loadReports();
