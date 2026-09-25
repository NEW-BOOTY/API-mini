// Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
use std::collections::{HashMap, VecDeque};
use std::io::{self, BufRead};
use serde::{Deserialize, Serialize};
use sha2::{Sha256, Digest};

/// Maximum number of payload hashes retained in the dedup window.
/// Prevents unbounded memory growth on high-cardinality streams.
const MAX_SEEN: usize = 100_000;

#[derive(Deserialize, Serialize)]
struct Event {
    id: String,
    timestamp: u64,
    payload: String,
}

fn hash_payload(s: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(s.as_bytes());
    format!("{:x}", hasher.finalize())
}

fn main() {
    let stdin = io::stdin();
    // seen: hash -> timestamp of last occurrence
    let mut seen: HashMap<String, u64> = HashMap::new();
    // insertion-order queue for bounded eviction (LRU-lite)
    let mut order: VecDeque<String> = VecDeque::new();

    for line in stdin.lock().lines() {
        let line = match line {
            Ok(l) => l,
            Err(e) => {
                eprintln!("read error: {e}");
                break;
            }
        };
        let evt = match serde_json::from_str::<Event>(&line) {
            Ok(e) => e,
            Err(_) => continue, // skip non-event lines silently
        };
        let h = hash_payload(&evt.payload);
        if let Some(ts) = seen.get(&h) {
            if evt.timestamp.abs_diff(*ts) < 5000 {
                eprintln!("DUP: {}", evt.id);
                continue;
            }
        }
        // Evict oldest entry when capacity is reached
        if seen.len() >= MAX_SEEN {
            if let Some(oldest) = order.pop_front() {
                seen.remove(&oldest);
            }
        }
        order.push_back(h.clone());
        seen.insert(h, evt.timestamp);
        println!("{}", serde_json::to_string(&evt).unwrap());
    }
}
// End of file. © 2026 Devin B. Royal. All rights reserved.
