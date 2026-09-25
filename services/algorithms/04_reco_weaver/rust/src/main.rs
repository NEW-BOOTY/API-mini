/*
Copyright (c) 2026 Devin B. Royal. All rights reserved.
Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
Proprietary and confidential.
*/

use std::collections::{HashMap, HashSet};
use std::env;
use std::error::Error;
use std::fs::File;
use std::io::{BufRead, BufReader};

#[derive(Debug, Clone)]
struct Interaction {
    user: String,
    item: String,
    action: String,
    rating: f64,
}

#[derive(Debug)]
struct Recommendation {
    item: String,
    score: f64,
    reasons: Vec<String>,
}

fn usage() {
    eprintln!("RecoWeaver — interpretable recommendation engine");
    eprintln!("Usage: reco_weaver --input FILE --user USER [--limit N]");
    eprintln!("Input CSV columns: user,item,action,rating,timestamp. Lines starting with # are ignored.");
}

fn action_weight(action: &str) -> f64 {
    match action.to_ascii_lowercase().as_str() {
        "buy" | "purchase" | "complete" => 3.0,
        "save" | "favorite" => 2.2,
        "click" | "view" => 1.0,
        "dismiss" | "hide" => -2.0,
        _ => 0.8,
    }
}

fn parse_csv_line(line: &str) -> Vec<String> {
    let mut fields = Vec::new();
    let mut current = String::new();
    let mut in_quotes = false;
    let mut chars = line.chars().peekable();
    while let Some(ch) = chars.next() {
        match ch {
            '"' => {
                if in_quotes && chars.peek() == Some(&'"') {
                    current.push('"');
                    chars.next();
                } else {
                    in_quotes = !in_quotes;
                }
            }
            ',' if !in_quotes => {
                fields.push(current.trim().to_string());
                current.clear();
            }
            _ => current.push(ch),
        }
    }
    fields.push(current.trim().to_string());
    fields
}

fn read_interactions(path: &str) -> Result<Vec<Interaction>, Box<dyn Error>> {
    let file = File::open(path)?;
    let reader = BufReader::new(file);
    let mut interactions = Vec::new();
    let mut header_seen = false;
    for raw in reader.lines() {
        let line = raw?;
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') { continue; }
        if !header_seen {
            header_seen = true;
            if trimmed.to_ascii_lowercase().contains("user,item") { continue; }
        }
        let fields = parse_csv_line(trimmed);
        if fields.len() < 4 { continue; }
        let rating = fields[3].parse::<f64>().unwrap_or(1.0).clamp(0.0, 5.0);
        interactions.push(Interaction { user: fields[0].clone(), item: fields[1].clone(), action: fields[2].clone(), rating });
    }
    if interactions.is_empty() { return Err("no interactions found".into()); }
    Ok(interactions)
}

fn cosine_similarity(a: &HashMap<String, f64>, b: &HashMap<String, f64>) -> f64 {
    let mut dot = 0.0;
    let mut norm_a = 0.0;
    let mut norm_b = 0.0;
    for value in a.values() { norm_a += value * value; }
    for value in b.values() { norm_b += value * value; }
    for (item, av) in a {
        if let Some(bv) = b.get(item) { dot += av * bv; }
    }
    if norm_a == 0.0 || norm_b == 0.0 { 0.0 } else { dot / (norm_a.sqrt() * norm_b.sqrt()) }
}

fn recommend(interactions: &[Interaction], target_user: &str, limit: usize) -> Vec<Recommendation> {
    let mut user_vectors: HashMap<String, HashMap<String, f64>> = HashMap::new();
    let mut popularity: HashMap<String, f64> = HashMap::new();
    for interaction in interactions {
        let weight = action_weight(&interaction.action) * (1.0 + interaction.rating / 5.0);
        *user_vectors.entry(interaction.user.clone()).or_default().entry(interaction.item.clone()).or_default() += weight;
        *popularity.entry(interaction.item.clone()).or_default() += weight.max(0.0);
    }

    let target = user_vectors.get(target_user).cloned().unwrap_or_default();
    let seen: HashSet<String> = target.keys().cloned().collect();
    let mut scores: HashMap<String, f64> = HashMap::new();
    let mut reasons: HashMap<String, Vec<String>> = HashMap::new();

    for (user, vector) in &user_vectors {
        if user == target_user { continue; }
        let sim = cosine_similarity(&target, vector);
        if sim <= 0.0 { continue; }
        for (item, weight) in vector {
            if seen.contains(item) { continue; }
            let contribution = sim * weight;
            *scores.entry(item.clone()).or_default() += contribution;
            reasons.entry(item.clone()).or_default().push(format!("similar user {} contributed {:.3}", user, contribution));
        }
    }

    for (item, pop) in &popularity {
        if seen.contains(item) { continue; }
        let contribution = pop.ln_1p() * 0.35;
        *scores.entry(item.clone()).or_default() += contribution;
        reasons.entry(item.clone()).or_default().push(format!("global demand contributed {:.3}", contribution));
    }

    let mut output: Vec<Recommendation> = scores.into_iter()
        .map(|(item, score)| Recommendation { item: item.clone(), score, reasons: reasons.remove(&item).unwrap_or_default() })
        .collect();
    output.sort_by(|a, b| b.score.partial_cmp(&a.score).unwrap_or(std::cmp::Ordering::Equal).then(a.item.cmp(&b.item)));
    output.truncate(limit);
    output
}

fn escape_json(value: &str) -> String {
    value.replace('\\', "\\\\").replace('"', "\\\"").replace('\n', "\\n").replace('\r', "\\r").replace('\t', "\\t")
}

fn main() -> Result<(), Box<dyn Error>> {
    let args: Vec<String> = env::args().collect();
    let mut input = String::new();
    let mut user = String::new();
    let mut limit = 5usize;
    let mut i = 1;
    while i < args.len() {
        match args[i].as_str() {
            "--input" | "-i" => { i += 1; input = args.get(i).ok_or("missing --input value")?.clone(); }
            "--user" | "-u" => { i += 1; user = args.get(i).ok_or("missing --user value")?.clone(); }
            "--limit" => { i += 1; limit = args.get(i).ok_or("missing --limit value")?.parse::<usize>()?; }
            "--help" | "-h" => { usage(); return Ok(()); }
            other => return Err(format!("unknown argument: {}", other).into()),
        }
        i += 1;
    }
    if input.is_empty() || user.is_empty() { usage(); return Err("--input and --user are required".into()); }
    let interactions = read_interactions(&input)?;
    let recommendations = recommend(&interactions, &user, limit.max(1));

    println!("{{");
    println!("  \"algorithm\": \"RecoWeaver\",");
    println!("  \"user\": \"{}\",", escape_json(&user));
    println!("  \"recommendations\": [");
    for (idx, rec) in recommendations.iter().enumerate() {
        println!("    {{");
        println!("      \"rank\": {},", idx + 1);
        println!("      \"item\": \"{}\",", escape_json(&rec.item));
        println!("      \"score\": {:.4},", rec.score);
        println!("      \"reasons\": [");
        for (ridx, reason) in rec.reasons.iter().enumerate() {
            let suffix = if ridx + 1 == rec.reasons.len() { "" } else { "," };
            println!("        \"{}\"{}", escape_json(reason), suffix);
        }
        println!("      ]");
        let suffix = if idx + 1 == recommendations.len() { "" } else { "," };
        println!("    }}{}", suffix);
    }
    println!("  ]");
    println!("}}");
    Ok(())
}

/* End of file. © 2026 Devin B. Royal. All rights reserved. */
