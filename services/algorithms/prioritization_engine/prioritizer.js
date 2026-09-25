// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

/**
 * Multi-Factor Prioritization Engine:
 *   Computes priority score = (urgency * 0.4) + (importance * 0.4) - (effort * 0.2)
 *   adjusted by dependency fan-out.
 */
function prioritizeTasks(tasks) {
  if (!Array.isArray(tasks)) throw new Error("Input must be an array of tasks");

  // build reverse dependency index
  const dependentsCount = {};
  tasks.forEach(t => {
    if (t.dependencies) {
      t.dependencies.forEach(depId => {
        dependentsCount[depId] = (dependentsCount[depId] || 0) + 1;
      });
    }
  });

  const scored = tasks.map(t => {
    const urgency = t.urgency || 1;
    const importance = t.importance || 1;
    const effort = t.effort || 1;
    const depFactor = Math.log((dependentsCount[t.id] || 0) + 1) + 1;
    const baseScore = urgency * 0.4 + importance * 0.4 - effort * 0.2;
    const adjusted = baseScore * depFactor;
    return { ...t, priority_score: Math.round(adjusted * 100) / 100, dep_factor: depFactor };
  });

  scored.sort((a, b) => b.priority_score - a.priority_score);
  return scored;
}

module.exports = { prioritizeTasks };

// End of file. © 2026 Devin B. Royal. All rights reserved.
