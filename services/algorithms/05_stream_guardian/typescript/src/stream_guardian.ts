// Copyright (c) 2026 Devin B. Royal. All rights reserved.
// Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
// Proprietary and confidential.

// @ts-nocheck
import * as fs from "node:fs";

type JsonRecord = Record<string, unknown>;

type ResolvedRecord = {
  key: string;
  winner: JsonRecord;
  duplicates: number;
  conflicts: string[];
};

const DEFAULT_PRIORITY: Record<string, number> = { core: 100, primary: 90, partner: 60, edge: 40, unknown: 10 };

function usage(): void {
  console.error(`StreamGuardian — event deduplication and conflict resolution.

Input: NDJSON events with entity or id, version, updated_at, source, and payload.
Output: JSON containing resolved records and conflict report.

Usage:
  node dist/stream_guardian.mjs --input FILE [--key entity] [--merge safe]

Example:
  node dist/stream_guardian.mjs --input ../../../samples/stream/events.ndjson --key entity --merge safe`);
}

function asNumber(value: unknown, fallback = 0): number {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
}

function asTime(value: unknown): number {
  const parsed = Date.parse(String(value ?? ""));
  return Number.isFinite(parsed) ? parsed : 0;
}

function sourcePriority(value: unknown): number {
  const key = String(value ?? "unknown").toLowerCase();
  return DEFAULT_PRIORITY[key] ?? DEFAULT_PRIORITY.unknown;
}

function compareEvents(a: JsonRecord, b: JsonRecord): number {
  const versionDelta = asNumber(a.version) - asNumber(b.version);
  if (versionDelta !== 0) return versionDelta;
  const timeDelta = asTime(a.updated_at) - asTime(b.updated_at);
  if (timeDelta !== 0) return timeDelta;
  return sourcePriority(a.source) - sourcePriority(b.source);
}

function objectPayload(event: JsonRecord): JsonRecord {
  const payload = event.payload;
  return payload && typeof payload === "object" && !Array.isArray(payload) ? payload as JsonRecord : {};
}

function safeMerge(winner: JsonRecord, challenger: JsonRecord, conflicts: string[]): JsonRecord {
  const merged: JsonRecord = { ...winner };
  const winnerPayload = objectPayload(winner);
  const challengerPayload = objectPayload(challenger);
  const payload: JsonRecord = { ...winnerPayload };
  for (const [field, value] of Object.entries(challengerPayload)) {
    if (!(field in payload)) {
      payload[field] = value;
    } else if (JSON.stringify(payload[field]) !== JSON.stringify(value)) {
      conflicts.push(`payload.${field}`);
    }
  }
  merged.payload = payload;
  return merged;
}

function parseArgs(argv: string[]): { input: string; key: string; merge: string } {
  const out = { input: "", key: "entity", merge: "safe" };
  for (let i = 2; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "--help" || arg === "-h") { usage(); process.exit(0); }
    if (arg === "--input" || arg === "-i") { out.input = argv[++i] ?? ""; continue; }
    if (arg === "--key") { out.key = argv[++i] ?? "entity"; continue; }
    if (arg === "--merge") { out.merge = argv[++i] ?? "safe"; continue; }
    throw new Error(`unknown argument: ${arg}`);
  }
  if (!out.input) throw new Error("--input is required");
  return out;
}

function main(): void {
  const args = parseArgs(process.argv);
  const text = fs.readFileSync(args.input, "utf8");
  const groups = new Map<string, JsonRecord[]>();
  for (const line of text.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) continue;
    const event = JSON.parse(trimmed) as JsonRecord;
    if ("_copyright" in event || "_footer" in event) continue;
    const key = String(event[args.key] ?? event.id ?? "");
    if (!key) continue;
    const list = groups.get(key) ?? [];
    list.push(event);
    groups.set(key, list);
  }

  const resolved: ResolvedRecord[] = [];
  for (const [key, events] of groups.entries()) {
    events.sort((a, b) => compareEvents(b, a));
    let winner = events[0];
    const conflicts: string[] = [];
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
} catch (error) {
  console.error(`StreamGuardian error: ${(error as Error).message}`);
  process.exit(1);
}

// End of file. © 2026 Devin B. Royal. All rights reserved.
