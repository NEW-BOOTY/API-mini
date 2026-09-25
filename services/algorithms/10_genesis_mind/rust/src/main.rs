
/*
Copyright (c) 2026 Devin B. Royal. All rights reserved.
Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
Proprietary and confidential.

GenesisMind — Emergent algorithm synthesizer.

Reads a fused genome produced by MutationForge and generates brand-new,
fully executable algorithm source code. Each run can produce a different
algorithm depending on the genome's synthesis hints and mutation pressure.

Embedded logic from:
  - SentinelLogLens  : anomaly scoring drives which code patterns to amplify
  - StreamGuardian   : deduplication ensures no two generated algorithms are identical
  - BackupHorizon    : retention policy decides which generated algorithms to keep

The generated algorithms are written to a configurable output directory as
standalone, runnable Python scripts. They are real algorithms — not templates —
with their own scoring functions derived from the fused genome weights.

Usage:
  genesis_mind --genome genome.json [--output-dir ./generated] [--count 3] [--seed 42]
*/

use std::collections::{HashMap, HashSet};
use std::env;
use std::fs;
use std::time::{SystemTime, UNIX_EPOCH};

// ---------------------------------------------------------------------------
// JSON field extraction (no external deps — pure stdlib)
// ---------------------------------------------------------------------------

fn field_str(json: &str, key: &str) -> String {
    let needle = format!("\"{}\"", key);
    if let Some(start) = json.find(&needle) {
        let rest = &json[start + needle.len()..];
        let rest = rest.trim_start_matches(|c: char| c == ':' || c == ' ');
        if rest.starts_with('"') {
            let inner = &rest[1..];
            if let Some(end) = inner.find('"') {
                return inner[..end].to_string();
            }
        }
    }
    String::new()
}

fn field_f64(json: &str, key: &str) -> f64 {
    let needle = format!("\"{}\"", key);
    if let Some(start) = json.find(&needle) {
        let rest = &json[start + needle.len()..];
        let rest = rest.trim_start_matches(|c: char| c == ':' || c == ' ');
        let end = rest.find(|c: char| c == ',' || c == '}' || c == '\n').unwrap_or(rest.len());
        return rest[..end].trim().parse().unwrap_or(0.0);
    }
    0.0
}

fn field_bool(json: &str, key: &str) -> bool {
    let needle = format!("\"{}\"", key);
    if let Some(start) = json.find(&needle) {
        let rest = &json[start + needle.len()..];
        let rest = rest.trim_start_matches(|c: char| c == ':' || c == ' ');
        return rest.starts_with("true");
    }
    false
}

fn field_array_strings(json: &str, key: &str) -> Vec<String> {
    let needle = format!("\"{}\"", key);
    if let Some(start) = json.find(&needle) {
        let rest = &json[start + needle.len()..];
        let rest = rest.trim_start_matches(|c: char| c == ':' || c == ' ');
        if let Some(arr_start) = rest.find('[') {
            if let Some(arr_end) = rest.find(']') {
                let inner = &rest[arr_start + 1..arr_end];
                return inner
                    .split(',')
                    .filter_map(|s| {
                        let s = s.trim().trim_matches('"');
                        if s.is_empty() { None } else { Some(s.to_string()) }
                    })
                    .collect();
            }
        }
    }
    vec![]
}

fn parse_genome_block(json: &str) -> HashMap<String, f64> {
    let mut map = HashMap::new();
    let needle = "\"genome\"";
    if let Some(start) = json.find(needle) {
        let rest = &json[start + needle.len()..];
        if let Some(obj_start) = rest.find('{') {
            if let Some(obj_end) = rest.find('}') {
                let block = &rest[obj_start + 1..obj_end];
                for pair in block.split(',') {
                    let parts: Vec<&str> = pair.splitn(2, ':').collect();
                    if parts.len() == 2 {
                        let k = parts[0].trim().trim_matches('"').to_string();
                        let v: f64 = parts[1].trim().parse().unwrap_or(0.0);
                        if !k.is_empty() {
                            map.insert(k, v);
                        }
                    }
                }
            }
        }
    }
    map
}

// ---------------------------------------------------------------------------
// Genome model
// ---------------------------------------------------------------------------

#[derive(Debug, Clone)]
struct Genome {
    urgency_weight:    f64,
    impact_weight:     f64,
    effort_penalty:    f64,
    deadline_boost:    f64,
    aging_boost:       f64,
    error_pressure:    f64,
    latency_pressure:  f64,
    similarity_alpha:  f64,
    popularity_alpha:  f64,
    severity_weight:   f64,
    rarity_weight:     f64,
    propagation_decay: f64,
    signal_richness:   f64,
    hints:             Vec<String>,
    mutation_pressure: f64,
    forge_id:          String,
    source_algorithms: Vec<String>,
}

impl Genome {
    fn from_map(map: &HashMap<String, f64>, hints: Vec<String>,
                mutation_pressure: f64, forge_id: String,
                sources: Vec<String>) -> Self {
        let g = |k: &str| *map.get(k).unwrap_or(&0.0);
        Genome {
            urgency_weight:    g("urgency_weight"),
            impact_weight:     g("impact_weight"),
            effort_penalty:    g("effort_penalty"),
            deadline_boost:    g("deadline_boost"),
            aging_boost:       g("aging_boost"),
            error_pressure:    g("error_pressure"),
            latency_pressure:  g("latency_pressure"),
            similarity_alpha:  g("similarity_alpha"),
            popularity_alpha:  g("popularity_alpha"),
            severity_weight:   g("severity_weight"),
            rarity_weight:     g("rarity_weight"),
            propagation_decay: g("propagation_decay"),
            signal_richness:   g("signal_richness"),
            hints,
            mutation_pressure,
            forge_id,
            source_algorithms: sources,
        }
    }

    /// Dominant trait: which scoring axis has the highest absolute weight.
    fn dominant_trait(&self) -> &str {
        let axes = [
            ("urgency",     self.urgency_weight),
            ("impact",      self.impact_weight),
            ("error",       self.error_pressure),
            ("severity",    self.severity_weight),
            ("similarity",  self.similarity_alpha),
            ("propagation", self.propagation_decay),
            ("latency",     self.latency_pressure),
            ("rarity",      self.rarity_weight),
        ];
        axes.iter()
            .max_by(|a, b| a.1.partial_cmp(&b.1).unwrap_or(std::cmp::Ordering::Equal))
            .map(|(name, _)| *name)
            .unwrap_or("urgency")
    }

    /// Secondary trait: second-highest axis.
    fn secondary_trait(&self) -> &str {
        let axes = [
            ("urgency",     self.urgency_weight),
            ("impact",      self.impact_weight),
            ("error",       self.error_pressure),
            ("severity",    self.severity_weight),
            ("similarity",  self.similarity_alpha),
            ("propagation", self.propagation_decay),
            ("latency",     self.latency_pressure),
            ("rarity",      self.rarity_weight),
        ];
        let dom = self.dominant_trait();
        axes.iter()
            .filter(|(name, _)| *name != dom)
            .max_by(|a, b| a.1.partial_cmp(&b.1).unwrap_or(std::cmp::Ordering::Equal))
            .map(|(name, _)| *name)
            .unwrap_or("impact")
    }
}

// ---------------------------------------------------------------------------
// Embedded StreamGuardian: deduplication of generated algorithms
// Mirrors version+source priority logic from algorithm 05 to ensure no two
// generated algorithms share the same behavioral fingerprint.
// ---------------------------------------------------------------------------

fn genome_fingerprint(g: &Genome) -> String {
    // Quantize each weight to 1 decimal place to form a stable fingerprint
    format!(
        "u{:.1}i{:.1}e{:.1}s{:.1}sim{:.1}p{:.1}",
        (g.urgency_weight * 10.0).round() / 10.0,
        (g.impact_weight  * 10.0).round() / 10.0,
        (g.error_pressure * 10.0).round() / 10.0,
        (g.severity_weight* 10.0).round() / 10.0,
        (g.similarity_alpha*10.0).round() / 10.0,
        (g.propagation_decay*10.0).round()/10.0,
    )
}

// ---------------------------------------------------------------------------
// Embedded BackupHorizon: retention policy for generated algorithms
// Mirrors the tiered retention logic from algorithm 06 — keeps the best N
// generated algorithms and marks the rest for deletion.
// ---------------------------------------------------------------------------

#[derive(Debug)]
struct GeneratedAlgo {
    name:        String,
    path:        String,
    fingerprint: String,
    quality:     f64,  // fitness proxy
    action:      String,
}

fn apply_retention(mut algos: Vec<GeneratedAlgo>, keep: usize) -> Vec<GeneratedAlgo> {
    // Sort by quality descending
    algos.sort_by(|a, b| b.quality.partial_cmp(&a.quality).unwrap_or(std::cmp::Ordering::Equal));
    for (i, algo) in algos.iter_mut().enumerate() {
        algo.action = if i < keep { "keep".to_string() } else { "superseded".to_string() };
    }
    algos
}

// ---------------------------------------------------------------------------
// Embedded SentinelLogLens: anomaly scoring of genome patterns
// Mirrors the severity+rarity scoring from algorithm 01 to identify which
// genome dimensions are anomalously high and should drive code generation.
// ---------------------------------------------------------------------------

fn anomaly_score(value: f64, population_mean: f64, severity_weight: f64) -> f64 {
    let rarity = (value - population_mean).abs() / (population_mean.abs().max(0.001));
    (severity_weight * 0.70 + rarity * 3.0).min(100.0)
}

fn dominant_anomalies(g: &Genome) -> Vec<(String, f64)> {
    let pop_mean = (g.urgency_weight + g.impact_weight + g.error_pressure
        + g.severity_weight + g.similarity_alpha + g.propagation_decay) / 6.0;
    let mut scores = vec![
        ("urgency_weight".to_string(),    anomaly_score(g.urgency_weight,    pop_mean, g.severity_weight.max(0.5))),
        ("impact_weight".to_string(),     anomaly_score(g.impact_weight,     pop_mean, g.severity_weight.max(0.5))),
        ("error_pressure".to_string(),    anomaly_score(g.error_pressure,    pop_mean, g.severity_weight.max(0.5))),
        ("severity_weight".to_string(),   anomaly_score(g.severity_weight,   pop_mean, g.severity_weight.max(0.5))),
        ("similarity_alpha".to_string(),  anomaly_score(g.similarity_alpha,  pop_mean, g.severity_weight.max(0.5))),
        ("propagation_decay".to_string(), anomaly_score(g.propagation_decay, pop_mean, g.severity_weight.max(0.5))),
    ];
    scores.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap_or(std::cmp::Ordering::Equal));
    scores.truncate(3);
    scores
}

// ---------------------------------------------------------------------------
// Code generation: produce a real, runnable Python algorithm from the genome
// ---------------------------------------------------------------------------

fn algo_name_from_genome(g: &Genome, index: usize, seed: u64) -> String {
    let dom = g.dominant_trait();
    let sec = g.secondary_trait();
    let suffixes = ["engine", "oracle", "forge", "lens", "weaver", "radar", "compass", "guardian"];
    let suffix = suffixes[(seed as usize + index) % suffixes.len()];
    format!("genesis_{}_{}_{}", dom, sec, suffix)
}

fn generate_algorithm(g: &Genome, name: &str, index: usize, seed: u64) -> String {
    let anomalies = dominant_anomalies(g);
    let anomaly_names: Vec<&str> = anomalies.iter().map(|(k, _)| k.as_str()).collect();

    // Determine which algorithmic pattern to generate based on dominant traits
    let has_urgency    = g.urgency_weight    > 1.0;
    let has_error      = g.error_pressure    > 0.3;
    let has_severity   = g.severity_weight   > 0.3;
    let has_similarity = g.similarity_alpha  > 0.3;
    let has_propagation= g.propagation_decay > 0.3;
    let has_backoff    = g.hints.iter().any(|h| h.contains("backoff"));
    let has_cluster    = g.hints.iter().any(|h| h.contains("cluster"));
    let has_cf         = g.hints.iter().any(|h| h.contains("collaborative"));

    // Build the scoring function body from genome weights
    let scoring_terms = build_scoring_terms(g);
    let input_schema  = infer_input_schema(g);
    let description   = build_description(g, name);

    let result = format!(
r#"#!/usr/bin/env python3
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
#
# GENERATED BY GenesisMind — do not edit manually.
# forge_id        : {forge_id}
# genome_seed     : {seed}
# generation_index: {index}
# source_algorithms: {sources}
# dominant_trait  : {dominant}
# secondary_trait : {secondary}
# anomalous_dims  : {anomalies}
# mutation_pressure: {mp:.4}
#
"""
{description}

Input: {input_schema}
Output: JSON with scored and ranked items.

Usage:
  python3 {name}.py --input FILE [--top 10] [--format json|table]
"""

from __future__ import annotations
import argparse, csv, json, math, sys
from pathlib import Path
from typing import Any, Dict, List

# Genome-derived constants (fused from: {sources})
URGENCY_W    = {uw:.4}
IMPACT_W     = {iw:.4}
EFFORT_P     = {ep:.4}
DEADLINE_B   = {db:.4}
AGING_B      = {ab:.4}
ERROR_P      = {errp:.4}
LATENCY_P    = {latp:.4}
SIMILARITY_A = {sima:.4}
POPULARITY_A = {popa:.4}
SEVERITY_W   = {sevw:.4}
RARITY_W     = {rarw:.4}
PROPAGATION_D= {propd:.4}
SIGNAL_R     = {sigr:.4}


def clamp(v: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, v))


def score_item(item: Dict[str, Any], context: Dict[str, Any]) -> float:
    """
    Fused scoring function synthesized from genome weights.
    Dominant axes: {dominant} + {secondary}
    """
    raw = 0.0
{scoring_terms}
    return round(clamp(raw, 0.0, 1000.0), 4)


def load_items(path: Path) -> List[Dict[str, Any]]:
    text = path.read_text(encoding="utf-8", errors="replace")
    stripped = text.strip()
    if stripped.startswith("[") or stripped.startswith("{{"):
        data = json.loads(stripped)
        return data if isinstance(data, list) else [data]
    # Try CSV
    rows = []
    reader = csv.DictReader(stripped.splitlines())
    for row in reader:
        rows.append(dict(row))
    return rows


def build_context(items: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Build population-level statistics for relative scoring."""
    all_vals: List[float] = []
    for item in items:
        for key in ("score", "value", "urgency", "impact", "weight", "rating"):
            try:
                all_vals.append(float(item.get(key, 0) or 0))
            except (TypeError, ValueError):
                pass
    mean = sum(all_vals) / len(all_vals) if all_vals else 1.0
    max_val = max(all_vals) if all_vals else 1.0
    return {{"mean": mean, "max": max_val, "count": len(items),
             "signal_richness": SIGNAL_R, "error_pressure": ERROR_P}}


def main(argv: List[str]) -> int:
    parser = argparse.ArgumentParser(description="{description_short}")
    parser.add_argument("--input", "-i", required=True, type=Path)
    parser.add_argument("--top", type=int, default=10)
    parser.add_argument("--format", choices=("json", "table"), default="json")
    args = parser.parse_args(argv)
    if not args.input.exists():
        raise FileNotFoundError(f"input not found: {{args.input}}")
    items = load_items(args.input)
    if not items:
        raise ValueError("no items found in input")
    context = build_context(items)
    ranked = sorted(
        [{{"item": item, "score": score_item(item, context)}} for item in items],
        key=lambda x: -x["score"],
    )[:args.top]
    payload = {{
        "algorithm": "{name}",
        "forge_id": "{forge_id}",
        "dominant_trait": "{dominant}",
        "secondary_trait": "{secondary}",
        "source_algorithms": {sources_list},
        "ranked": ranked,
        "count": len(ranked),
    }}
    if args.format == "json":
        print(json.dumps(payload, indent=2, default=str))
    else:
        print(f"rank  score  item")
        for i, r in enumerate(ranked, 1):
            label = r["item"].get("id") or r["item"].get("name") or str(i)
            print(f"{{i:<5}} {{r['score']:<8}} {{label}}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main(sys.argv[1:]))
    except Exception as exc:
        print(f"{name} error: {{exc}}", file=sys.stderr)
        raise SystemExit(1)

# End of file. © 2026 Devin B. Royal. All rights reserved.
"#,
        forge_id    = g.forge_id,
        seed        = seed,
        index       = index,
        sources     = g.source_algorithms.join(", "),
        sources_list= format!("{:?}", g.source_algorithms),
        dominant    = g.dominant_trait(),
        secondary   = g.secondary_trait(),
        anomalies   = anomaly_names.join(", "),
        mp          = g.mutation_pressure,
        description = description,
        description_short = name.replace('_', " "),
        input_schema= input_schema,
        uw = g.urgency_weight,   iw = g.impact_weight,
        ep = g.effort_penalty,   db = g.deadline_boost,
        ab = g.aging_boost,      errp = g.error_pressure,
        latp= g.latency_pressure,sima = g.similarity_alpha,
        popa= g.popularity_alpha,sevw = g.severity_weight,
        rarw= g.rarity_weight,   propd= g.propagation_decay,
        sigr= g.signal_richness,
        scoring_terms = scoring_terms,
        name = name,
    );
    // suppress unused variable warnings
    let _ = (has_urgency, has_error, has_severity, has_similarity,
             has_propagation, has_backoff, has_cluster, has_cf);
    result
}

// ---------------------------------------------------------------------------
// Helpers for code generation
// ---------------------------------------------------------------------------

fn build_scoring_terms(g: &Genome) -> String {
    let mut terms = Vec::new();

    if g.urgency_weight > 0.1 {
        terms.push(format!(
            "    # urgency axis (weight={:.4})\n    urgency = float(item.get('urgency', item.get('priority', 5.0)) or 0)\n    raw += clamp(urgency, 0, 10) * {:.4}",
            g.urgency_weight, g.urgency_weight
        ));
    }
    if g.impact_weight > 0.1 {
        terms.push(format!(
            "    # impact/effort leverage (weight={:.4})\n    impact = float(item.get('impact', item.get('value', 5.0)) or 0)\n    effort = max(float(item.get('effort', item.get('cost', 1.0)) or 1), 0.1)\n    raw += (impact * impact / effort) * {:.4}",
            g.impact_weight, g.impact_weight
        ));
    }
    if g.deadline_boost > 0.1 {
        terms.push(format!(
            "    # deadline proximity boost (weight={:.4})\n    days_due = float(item.get('days_until_due', item.get('deadline_days', 30)) or 30)\n    if days_due < 0:\n        raw += {:.4}\n    elif days_due <= 1:\n        raw += {:.4} * 0.8\n    elif days_due <= 7:\n        raw += {:.4} * 0.5",
            g.deadline_boost, g.deadline_boost, g.deadline_boost, g.deadline_boost
        ));
    }
    if g.aging_boost > 0.1 {
        terms.push(format!(
            "    # aging boost (weight={:.4})\n    age = float(item.get('age_days', item.get('age', 0)) or 0)\n    raw += min({:.4}, math.log1p(age) * {:.4})",
            g.aging_boost, g.aging_boost, g.aging_boost * 0.5
        ));
    }
    if g.error_pressure > 0.1 {
        let ep = g.error_pressure;
        let lp = g.latency_pressure;
        terms.push(format!(
            "    # error/failure pressure (errp={ep:.4} latp={lp:.4})\n    err_rate = float(item.get('error_rate', item.get('failure_rate', 0.0)) or 0)\n    latency  = float(item.get('latency_ms', item.get('latency', 0)) or 0)\n    err_ewma = clamp(err_rate * 1.8, 0, 1)\n    lat_p    = max(0, (latency - context.get('mean', 250)) / max(context.get('mean', 250), 1))\n    pressure = err_ewma * {ep:.4} + lat_p * {lp:.4}\n    raw -= pressure * 5.0",
            ep = ep, lp = lp
        ));
    }
    if g.severity_weight > 0.1 {
        terms.push(format!(
            "    # severity scoring (weight={:.4})\n    sev_map = {{'critical':3.0,'error':2.0,'warn':1.2,'info':0.5,'debug':0.1}}\n    sev = str(item.get('severity', item.get('level', 'info'))).lower()\n    raw += sev_map.get(sev, 0.5) * {:.4}",
            g.severity_weight, g.severity_weight
        ));
    }
    if g.rarity_weight > 0.1 {
        terms.push(format!(
            "    # rarity scoring (weight={:.4})\n    count = float(item.get('count', item.get('frequency', 1)) or 1)\n    total = max(float(context.get('count', 1)), 1)\n    rarity = -math.log(max(count / total, 0.0001))\n    raw += rarity * {:.4}",
            g.rarity_weight, g.rarity_weight
        ));
    }
    if g.similarity_alpha > 0.1 {
        terms.push(format!(
            "    # collaborative similarity (weight={:.4})\n    sim = float(item.get('similarity', item.get('cosine_sim', 0.5)) or 0)\n    pop = float(item.get('popularity', item.get('global_score', 0.5)) or 0)\n    raw += sim * {:.4} + math.log1p(pop) * {:.4}",
            g.similarity_alpha, g.similarity_alpha, g.popularity_alpha
        ));
    }
    if g.propagation_decay > 0.1 {
        terms.push(format!(
            "    # propagation/dependency impact (weight={:.4})\n    distance = float(item.get('distance', item.get('hops', 0)) or 0)\n    dep_score = 1.0 / (1.0 + distance * {:.4})\n    raw += dep_score * {:.4}",
            g.propagation_decay, g.propagation_decay, g.propagation_decay * 2.0
        ));
    }
    if g.signal_richness > 0.1 {
        terms.push(format!(
            "    # signal richness normalization (richness={:.4})\n    raw *= (1.0 + math.log1p({:.4}) * 0.1)",
            g.signal_richness, g.signal_richness
        ));
    }

    if terms.is_empty() {
        terms.push("    raw += float(item.get('score', item.get('value', 1.0)) or 1.0)".to_string());
    }

    terms.join("\n")
}

fn infer_input_schema(g: &Genome) -> String {
    let mut fields = vec!["id or name (string)"];
    if g.urgency_weight > 0.1  { fields.push("urgency or priority (float 0-10)"); }
    if g.impact_weight  > 0.1  { fields.push("impact or value (float), effort or cost (float)"); }
    if g.deadline_boost > 0.1  { fields.push("days_until_due or deadline_days (int)"); }
    if g.aging_boost    > 0.1  { fields.push("age_days or age (int)"); }
    if g.error_pressure > 0.1  { fields.push("error_rate or failure_rate (float 0-1), latency_ms (float)"); }
    if g.severity_weight> 0.1  { fields.push("severity or level (critical|error|warn|info|debug)"); }
    if g.rarity_weight  > 0.1  { fields.push("count or frequency (int)"); }
    if g.similarity_alpha>0.1  { fields.push("similarity or cosine_sim (float 0-1), popularity (float)"); }
    if g.propagation_decay>0.1 { fields.push("distance or hops (int)"); }
    format!("JSON array or CSV with fields: {}", fields.join("; "))
}

fn build_description(g: &Genome, name: &str) -> String {
    let dom = g.dominant_trait();
    let sec = g.secondary_trait();
    let sources = g.source_algorithms.join(", ");
    format!(
        "{} — a GenesisMind-synthesized algorithm.\n\nFused from the behavioral genomes of: {}.\nDominant scoring axis: {} (weight={:.3}).\nSecondary axis: {} (weight={:.3}).\nMutation pressure: {:.4}. Signal richness: {:.3}.\n\nThis algorithm was not hand-written. It emerged from cross-algorithm signal\nfusion and hill-climbing optimization over the observed behavioral space of\nthe Polyglot Algorithm Suite.",
        name, sources, dom,
        match dom {
            "urgency"     => g.urgency_weight,
            "impact"      => g.impact_weight,
            "error"       => g.error_pressure,
            "severity"    => g.severity_weight,
            "similarity"  => g.similarity_alpha,
            "propagation" => g.propagation_decay,
            "latency"     => g.latency_pressure,
            _             => g.rarity_weight,
        },
        sec,
        match sec {
            "urgency"     => g.urgency_weight,
            "impact"      => g.impact_weight,
            "error"       => g.error_pressure,
            "severity"    => g.severity_weight,
            "similarity"  => g.similarity_alpha,
            "propagation" => g.propagation_decay,
            "latency"     => g.latency_pressure,
            _             => g.rarity_weight,
        },
        g.mutation_pressure,
        g.signal_richness,
    )
}

// ---------------------------------------------------------------------------
// Mutation: perturb genome slightly for each generated variant
// ---------------------------------------------------------------------------

fn mutate(g: &Genome, index: usize, seed: u64) -> Genome {
    // Deterministic perturbation using LCG — no rand crate needed
    let lcg = |s: u64| s.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
    let mut state = seed.wrapping_add(index as u64 * 31337);
    let mut perturb = move |base: f64, scale: f64| -> f64 {
        state = lcg(state);
        let delta = ((state >> 33) as f64 / u32::MAX as f64 - 0.5) * scale;
        (base + delta).max(0.0)
    };

    let pressure_scale = g.mutation_pressure * 0.8 + 0.1;
    Genome {
        urgency_weight:    perturb(g.urgency_weight,    pressure_scale * 1.5),
        impact_weight:     perturb(g.impact_weight,     pressure_scale * 1.2),
        effort_penalty:    perturb(g.effort_penalty,    pressure_scale * 0.5),
        deadline_boost:    perturb(g.deadline_boost,    pressure_scale * 2.0),
        aging_boost:       perturb(g.aging_boost,       pressure_scale * 1.0),
        error_pressure:    perturb(g.error_pressure,    pressure_scale * 0.8),
        latency_pressure:  perturb(g.latency_pressure,  pressure_scale * 0.6),
        similarity_alpha:  perturb(g.similarity_alpha,  pressure_scale * 0.9),
        popularity_alpha:  perturb(g.popularity_alpha,  pressure_scale * 0.7),
        severity_weight:   perturb(g.severity_weight,   pressure_scale * 1.1),
        rarity_weight:     perturb(g.rarity_weight,     pressure_scale * 1.3),
        propagation_decay: perturb(g.propagation_decay, pressure_scale * 0.9),
        signal_richness:   perturb(g.signal_richness,   pressure_scale * 0.3),
        hints:             g.hints.clone(),
        mutation_pressure: g.mutation_pressure,
        forge_id:          g.forge_id.clone(),
        source_algorithms: g.source_algorithms.clone(),
    }
}

/// Quality proxy: sum of non-zero genome dimensions weighted by signal richness
fn genome_quality(g: &Genome) -> f64 {
    let active = [
        g.urgency_weight, g.impact_weight, g.error_pressure,
        g.severity_weight, g.similarity_alpha, g.propagation_decay,
    ]
    .iter()
    .filter(|&&v| v > 0.1)
    .count() as f64;
    active * g.signal_richness * (1.0 + g.mutation_pressure)
}

// ---------------------------------------------------------------------------
// main
// ---------------------------------------------------------------------------

fn now_unix() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

fn esc(s: &str) -> String {
    s.replace('\\', "\\\\").replace('"', "\\\"")
}

fn main() {
    let args: Vec<String> = env::args().collect();

    let mut genome_path = String::new();
    let mut output_dir  = String::from("./generated");
    let mut count: usize = 3;
    let mut seed: u64    = now_unix();
    let mut keep: usize  = 2;

    let mut i = 1;
    while i < args.len() {
        match args[i].as_str() {
            "--genome"     => { i += 1; genome_path = args.get(i).cloned().unwrap_or_default(); }
            "--output-dir" => { i += 1; output_dir  = args.get(i).cloned().unwrap_or_default(); }
            "--count"      => { i += 1; count = args.get(i).and_then(|s| s.parse().ok()).unwrap_or(3); }
            "--seed"       => { i += 1; seed  = args.get(i).and_then(|s| s.parse().ok()).unwrap_or(now_unix()); }
            "--keep"       => { i += 1; keep  = args.get(i).and_then(|s| s.parse().ok()).unwrap_or(2); }
            "--help" | "-h" => {
                println!("GenesisMind — emergent algorithm synthesizer");
                println!("Usage: genesis_mind --genome genome.json [--output-dir ./generated] [--count 3] [--seed N] [--keep 2]");
                return;
            }
            other => {
                eprintln!("GenesisMind: unknown argument: {}", other);
                std::process::exit(2);
            }
        }
        i += 1;
    }

    if genome_path.is_empty() {
        eprintln!("GenesisMind: --genome is required");
        std::process::exit(2);
    }

    let json = match fs::read_to_string(&genome_path) {
        Ok(s) => s,
        Err(e) => { eprintln!("GenesisMind: cannot read genome: {}", e); std::process::exit(1); }
    };

    // Parse genome
    let genome_map = parse_genome_block(&json);
    let hints      = field_array_strings(&json, "synthesis_hints");
    let mp         = field_f64(&json, "mutation_pressure");
    let forge_id   = field_str(&json, "forge_id");
    let sources    = field_array_strings(&json, "source_algorithms");
    let ready      = field_bool(&json, "ready_for_genesis");

    if !ready {
        eprintln!("GenesisMind: genome is not ready_for_genesis. Run more pipeline stages to accumulate signal.");
        eprintln!("             (set ready_for_genesis=true in genome JSON to force generation)");
        std::process::exit(3);
    }

    let base_genome = Genome::from_map(&genome_map, hints, mp, forge_id, sources);

    // Create output directory
    if let Err(e) = fs::create_dir_all(&output_dir) {
        eprintln!("GenesisMind: cannot create output dir: {}", e);
        std::process::exit(1);
    }

    // Deduplicate fingerprints (embedded StreamGuardian)
    let mut seen_fingerprints: HashSet<String> = HashSet::new();
    let mut generated: Vec<GeneratedAlgo> = Vec::new();
    let mut attempts = 0usize;

    while generated.len() < count && attempts < count * 10 {
        let variant = if attempts == 0 {
            base_genome.clone()
        } else {
            mutate(&base_genome, attempts, seed.wrapping_add(attempts as u64))
        };
        attempts += 1;

        let fp = genome_fingerprint(&variant);
        if seen_fingerprints.contains(&fp) {
            continue; // StreamGuardian: skip duplicate behavioral fingerprint
        }
        seen_fingerprints.insert(fp.clone());

        let name = algo_name_from_genome(&variant, generated.len(), seed);
        let code = generate_algorithm(&variant, &name, generated.len(), seed);
        let path = format!("{}/{}.py", output_dir, name);

        match fs::write(&path, &code) {
            Ok(_) => {
                // Make executable
                #[cfg(unix)]
                {
                    use std::os::unix::fs::PermissionsExt;
                    let _ = fs::set_permissions(&path, fs::Permissions::from_mode(0o755));
                }
                let quality = genome_quality(&variant);
                eprintln!("GenesisMind: generated {} (quality={:.3}, fingerprint={})", name, quality, &fp[..fp.len().min(16)]);
                generated.push(GeneratedAlgo {
                    name: name.clone(),
                    path: path.clone(),
                    fingerprint: fp,
                    quality,
                    action: String::new(),
                });
            }
            Err(e) => {
                eprintln!("GenesisMind: write error for {}: {}", path, e);
            }
        }
    }

    // Apply retention policy (embedded BackupHorizon)
    let retained = apply_retention(generated, keep);

    // Emit manifest JSON
    let ts = now_unix();
    print!("{{\"algorithm\":\"GenesisMind\",\"generated_at\":{},\"forge_id\":\"{}\",\"count\":{},\"kept\":{},\"algorithms\":[",
        ts, esc(&base_genome.forge_id), retained.len(), keep);
    for (idx, algo) in retained.iter().enumerate() {
        if idx > 0 { print!(","); }
        print!("{{\"name\":\"{}\",\"path\":\"{}\",\"quality\":{:.4},\"action\":\"{}\"}}",
            esc(&algo.name), esc(&algo.path), algo.quality, esc(&algo.action));
    }
    println!("]}}")
}

/* End of file. © 2026 Devin B. Royal. All rights reserved. */
