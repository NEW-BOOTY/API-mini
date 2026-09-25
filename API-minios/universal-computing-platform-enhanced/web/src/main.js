// Copyright (c) 2026, Devin B. Royal. All rights reserved.
// Plain-JS equivalent of main.ts so the dashboard works with zero build step.
async function loadReports() {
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
      const res = await fetch("../../reports/" + name);
      if (!res.ok) continue;
      const data = await res.json();
      const div = document.createElement("div");
      div.className = "card";
      div.innerHTML = "<h3>" + name + "</h3><pre>" + JSON.stringify(data, null, 2).slice(0, 2000) + "</pre>";
      container.appendChild(div);
    } catch (e) {
      // report not present yet
    }
  }
}
loadReports();
