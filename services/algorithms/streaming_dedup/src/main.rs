// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::env;
use std::io::{self, Read};
use std::fs;
use tiny_http::{Server, Response, Header};

#[derive(Deserialize, Serialize, Clone, Debug)]
struct Event {
    #[serde(default)]
    id: String,
    key: String,
    timestamp: i64,
    source_priority: u32,
    data: Option<serde_json::Value>,
}

#[derive(Debug)]
struct DedupState {
    best: HashMap<String, Event>,
}

impl DedupState {
    fn new() -> Self {
        DedupState { best: HashMap::new() }
    }

    fn process(&mut self, event: Event) -> (Event, String) {
        let key = event.key.clone();
        if let Some(prev) = self.best.get(&key) {
            if event.timestamp > prev.timestamp ||
               (event.timestamp == prev.timestamp && event.source_priority > prev.source_priority) {
                self.best.insert(key, event.clone());
                (event, "accepted: newer with higher precedence".to_string())
            } else {
                (prev.clone(), "rejected: older or lower precedence".to_string())
            }
        } else {
            self.best.insert(key, event.clone());
            (event, "accepted: first occurrence".to_string())
        }
    }
}

fn license_ok() -> bool {
    let key = env::var("LICENSE_KEY").unwrap_or_default();
    if key.is_empty() {
        return false;
    }
    let path = format!("{}/config/license.key", env::var("SUITE_ROOT").unwrap_or_else(|_| ".".into()));
    match fs::read_to_string(&path) {
        Ok(valid) => valid.trim() == key,
        Err(_) => false,
    }
}

fn handle_request(mut state: DedupState, mut request: tiny_http::Request) -> tiny_http::Response<io::Cursor<Vec<u8>>> {
    let key = request.headers().iter().find(|h| h.field.equiv("license-key"))
        .map(|h| h.value.clone().into_string()).unwrap_or_default();
    if key.is_empty() {
        let resp_data = serde_json::json!({ "error": "Missing LICENSE_KEY" }).to_string();
        return Response::from_string(resp_data)
            .with_status_code(403)
            .with_header(Header::from_bytes(&b"Content-Type"[..], &b"application/json"[..]).unwrap());
    }
    if !license_ok() {
        let resp_data = serde_json::json!({ "error": "Invalid license key" }).to_string();
        return Response::from_string(resp_data)
            .with_status_code(403)
            .with_header(Header::from_bytes(&b"Content-Type"[..], &b"application/json"[..]).unwrap());
    }

    let mut body_str = String::new();
    if let Err(_) = request.as_reader().read_to_string(&mut body_str) {
        return Response::from_string("{\"error\":\"bad request\"}")
            .with_status_code(400)
            .with_header(Header::from_bytes(&b"Content-Type"[..], &b"application/json"[..]).unwrap());
    }

    let events: Vec<Event> = match serde_json::from_str(&body_str) {
        Ok(v) => v,
        Err(_) => return Response::from_string("{\"error\":\"invalid json\"}")
            .with_status_code(400)
            .with_header(Header::from_bytes(&b"Content-Type"[..], &b"application/json"[..]).unwrap()),
    };

    let mut results = Vec::new();
    for event in events {
        let (deduped, reason) = state.process(event);
        results.push(serde_json::json!({
            "deduped": deduped,
            "reason": reason
        }));
    }

    let response_json = serde_json::to_string(&results).unwrap();
    Response::from_string(response_json)
        .with_header(Header::from_bytes(&b"Content-Type"[..], &b"application/json"[..]).unwrap())
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.get(1).map(|s| s == "--serve") == Some(true) {
        let port = env::var("PORT").unwrap_or_else(|_| "5004".to_string());
        let server = Server::http(format!("0.0.0.0:{}", port)).unwrap();
        println!("Dedup API serving on port {}", port);
        let state = DedupState::new();
        // In a real server we'd wrap in Arc<Mutex<DedupState>> for thread safety,
        // here simplified as single-threaded.
        for request in server.incoming_requests() {
            let resp = handle_request(state::new(), request); // simplified fresh state each time
            let _ = request.respond(resp);
        }
    } else {
        // CLI mode: read stdin JSON array
        let mut input = String::new();
        io::stdin().read_to_string(&mut input).expect("Failed to read stdin");
        let events: Vec<Event> = serde_json::from_str(&input).expect("Invalid JSON input");
        let mut state = DedupState::new();
        let mut results = Vec::new();
        for event in events {
            let (deduped, _reason) = state.process(event);
            results.push(deduped);
        }
        println!("{}", serde_json::to_string_pretty(&results).unwrap());
    }
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
