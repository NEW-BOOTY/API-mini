// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.
// @ts-nocheck
import * as fs from "node:fs";
const DEFAULT_PRIORITY = { core: 100, primary: 90, partner: 60, edge: 40, unknown: 10 };
function usage() {
    console.error(`StreamGuardian — event deduplication and conflict resolution.

Input: NDJSON events with entity or id, version, updated_at, source, and payload.
Output: JSON containing resolved records and conflict report.

Usage:
  node dist/stream_guardian.mjs --input FILE [--key entity] [--merge safe]

Example:
  node dist/stream_guardian.mjs --input ../../../samples/stream/events.ndjson --key entity --merge safe`);
}
function asNumber(value, fallback = 0) {
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : fallback;
}
function asTime(value) {
    const parsed = Date.parse(String(value ?? ""));
    return Number.isFinite(parsed) ? parsed : 0;
}
function sourcePriority(value) {
    const key = String(value ?? "unknown").toLowerCase();
    return DEFAULT_PRIORITY[key] ?? DEFAULT_PRIORITY.unknown;
}
function compareEvents(a, b) {
    const versionDelta = asNumber(a.version) - asNumber(b.version);
    if (versionDelta !== 0)
        return versionDelta;
    const timeDelta = asTime(a.updated_at) - asTime(b.updated_at);
    if (timeDelta !== 0)
        return timeDelta;
    return sourcePriority(a.source) - sourcePriority(b.source);
}
function objectPayload(event) {
    const payload = event.payload;
    return payload && typeof payload === "object" && !Array.isArray(payload) ? payload : {};
}
function safeMerge(winner, challenger, conflicts) {
    const merged = { ...winner };
    const winnerPayload = objectPayload(winner);
    const challengerPayload = objectPayload(challenger);
    const payload = { ...winnerPayload };
    for (const [field, value] of Object.entries(challengerPayload)) {
        if (!(field in payload)) {
            payload[field] = value;
        }
        else if (JSON.stringify(payload[field]) !== JSON.stringify(value)) {
            conflicts.push(`payload.${field}`);
        }
    }
    merged.payload = payload;
    return merged;
}
function parseArgs(argv) {
    const out = { input: "", key: "entity", merge: "safe" };
    for (let i = 2; i < argv.length; i += 1) {
        const arg = argv[i];
        if (arg === "--help" || arg === "-h") {
            usage();
            process.exit(0);
        }
        if (arg === "--input" || arg === "-i") {
            out.input = argv[++i] ?? "";
            continue;
        }
        if (arg === "--key") {
            out.key = argv[++i] ?? "entity";
            continue;
        }
        if (arg === "--merge") {
            out.merge = argv[++i] ?? "safe";
            continue;
        }
        throw new Error(`unknown argument: ${arg}`);
    }
    if (!out.input)
        throw new Error("--input is required");
    return out;
}
function main() {
    const args = parseArgs(process.argv);
    const text = fs.readFileSync(args.input, "utf8");
    const groups = new Map();
    for (const line of text.split(/\r?\n/)) {
        const trimmed = line.trim();
        if (!trimmed || trimmed.startsWith("#"))
            continue;
        const event = JSON.parse(trimmed);
        if ("_copyright" in event || "_footer" in event)
            continue;
        const key = String(event[args.key] ?? event.id ?? "");
        if (!key)
            continue;
        const list = groups.get(key) ?? [];
        list.push(event);
        groups.set(key, list);
    }
    const resolved = [];
    for (const [key, events] of groups.entries()) {
        events.sort((a, b) => compareEvents(b, a));
        let winner = events[0];
        const conflicts = [];
        if (args.merge === "safe") {
            for (const challenger of events.slice(1)) {
                winner = safeMerge(winner, challenger, conflicts);
            }
        }
        resolved.push({ key, winner, duplicates: Math.max(0, events.length - 1), conflicts: [...new Set(conflicts)].sort() });
    }
    resolved.sort((a, b) => a.key.localeCompare(b.key));
    console.log(JSON.stringify({ algorithm: "StreamGuardian", resolved, record_count: resolved.length }, null, 2));
}
try {
    main();
}
catch (error) {
    console.error(`StreamGuardian error: ${error.message}`);
    process.exit(1);
}
// End of file. © 2026 Devin B. Royal. All rights reserved.
