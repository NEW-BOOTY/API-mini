// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

use std::collections::hash_map::DefaultHasher;
use std::env;
use std::hash::{Hash, Hasher};
use std::io::{Read, Write};
use std::net::{TcpListener, TcpStream};

fn license_ok(req: &str) -> bool {
    req.contains("X-License-Key: DEVIN-ROYAL-ENTERPRISE-2026") ||
    req.contains("X-License-Key: JAVA1KIND-MARKETPLACE-DEMO-KEY") ||
    env::var("LICENSE_KEY").unwrap_or_default() == "DEVIN-ROYAL-ENTERPRISE-2026"
}

fn extract_records(body: &str) -> Vec<String> {
    let mut out = Vec::new();
    let mut in_str = false;
    let mut cur = String::new();
    let mut escape = false;
    for ch in body.chars() {
        if escape { cur.push(ch); escape = false; continue; }
        if ch == '\\' && in_str { escape = true; continue; }
        if ch == '"' {
            if in_str {
                if cur != "records" { out.push(cur.clone()); }
                cur.clear();
            }
            in_str = !in_str;
        } else if in_str {
            cur.push(ch);
        }
    }
    out
}

fn dedup(records: Vec<String>) -> String {
    let mut seen = std::collections::HashSet::new();
    let mut kept = Vec::new();
    let mut dropped = 0;
    for r in records {
        let normalized = r.trim().to_lowercase().replace("  ", " ");
        let mut hasher = DefaultHasher::new();
        normalized.hash(&mut hasher);
        let h = hasher.finish();
        if seen.insert(h) { kept.push(r); } else { dropped += 1; }
    }
    format!("{{\"algorithm\":\"ConflictAwareStreamDedup\",\"kept\":{:?},\"duplicates_dropped\":{}}}", kept, dropped)
}

fn handle(mut stream: TcpStream) {
    let mut buf = String::new();
    let _ = stream.read_to_string(&mut buf);
    let status_body = if !license_ok(&buf) {
        ("HTTP/1.1 401 Unauthorized", "{\"error\":\"missing_or_invalid_license_key\"}".to_string())
    } else {
        let body = buf.split("\r\n\r\n").last().unwrap_or("");
        ("HTTP/1.1 200 OK", dedup(extract_records(body)))
    };
    let resp = format!("{}\r\nContent-Type: application/json\r\nContent-Length: {}\r\n\r\n{}", status_body.0, status_body.1.len(), status_body.1);
    let _ = stream.write_all(resp.as_bytes());
}

fn main() {
    if env::args().any(|x| x == "serve") {
        let listener = TcpListener::bind("127.0.0.1:8103").expect("bind failed");
        println!("StreamDedup API listening on http://127.0.0.1:8103/v1/stream/dedup");
        for stream in listener.incoming().flatten() { handle(stream); }
    } else {
        let mut input = String::new();
        std::io::stdin().read_to_string(&mut input).unwrap();
        println!("{}", dedup(extract_records(&input)));
    }
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
