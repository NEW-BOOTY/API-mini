// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

use std::collections::BTreeMap;
use std::env;
use std::fs;

#[derive(Clone, Debug)]
struct Event {
    id: String,
    version: i64,
    timestamp: String,
    payload: String,
}

fn field(line: &str, name: &str) -> String {
    let needle = format!("\"{}\"", name);
    if let Some(start) = line.find(&needle) {
        if let Some(colon) = line[start..].find(':') {
            let rest = &line[start + colon + 1..];
            let trimmed = rest.trim_start();
            if let Some(after_quote) = trimmed.strip_prefix('"') {
                if let Some(end) = after_quote.find('"') {
                    return after_quote[..end].to_string();
                }
            } else {
                return trimmed.split([',', '}']).next().unwrap_or("").trim().to_string();
            }
        }
    }
    String::new()
}

fn parse_events(text: &str) -> Vec<Event> {
    text.lines()
        .filter(|line| line.trim().starts_with('{'))
        .map(|line| Event {
            id: field(line, "id"),
            version: field(line, "version").parse().unwrap_or(0),
            timestamp: field(line, "timestamp"),
            payload: field(line, "payload"),
        })
        .filter(|e| !e.id.is_empty())
        .collect()
}

fn better(a: &Event, b: &Event) -> bool {
    a.version > b.version || (a.version == b.version && a.timestamp > b.timestamp) || (a.version == b.version && a.timestamp == b.timestamp && a.payload > b.payload)
}

fn esc(s: &str) -> String {
    s.replace('\\', "\\\\").replace('"', "\\\"")
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.iter().any(|a| a == "--help") || !args.iter().any(|a| a == "--input") {
        println!("Usage: stream_reconcile --input events.ndjson\nNDJSON fields: id, version, timestamp, payload");
        return;
    }
    let idx = args.iter().position(|a| a == "--input").unwrap();
    let path = args.get(idx + 1).expect("--input requires a path");
    let text = fs::read_to_string(path).expect("failed to read input");
    let mut winners: BTreeMap<String, Event> = BTreeMap::new();
    let mut conflicts = 0;
    let mut duplicates = 0;
    for event in parse_events(&text) {
        match winners.get(&event.id) {
            None => { winners.insert(event.id.clone(), event); }
            Some(prev) => {
                if prev.version == event.version && prev.payload == event.payload {
                    duplicates += 1;
                } else {
                    conflicts += 1;
                    if better(&event, prev) {
                        winners.insert(event.id.clone(), event);
                    }
                }
            }
        }
    }
    println!("{{\"algorithm\":\"stream_reconcile\",\"duplicates\":{},\"conflicts\":{},\"records\":[", duplicates, conflicts);
    let mut first = true;
    for event in winners.values() {
        if !first { println!(","); }
        first = false;
        print!("{{\"id\":\"{}\",\"version\":{},\"timestamp\":\"{}\",\"payload\":\"{}\"}}", esc(&event.id), event.version, esc(&event.timestamp), esc(&event.payload));
    }
    println!("]}}");
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
