// =============================================================================
// Copyright © Devin B. Royal. All Rights Reserved.
// JAVA1KIND™ Operator Control Panel — client logic.
//
// Auth model:
//   - Boot: GET /api/session → 200 means session cookie valid → show dashboard
//                            → 401 means no session → show login form
//   - Login: POST /api/login {key: "..."} → server validates + sets HttpOnly cookie
//   - All API calls use credentials:'same-origin' so the cookie is sent automatically
//   - No key is ever stored in JS, sessionStorage, localStorage, or a header
//   - Logout: POST /api/logout → server clears cookie → show login form
// =============================================================================
"use strict";

let logsPaused = false;
let sseController = null;
const loaded = new Set();

// ── helpers ─────────────────────────────────────────────────────────────────
function el(id) { return document.getElementById(id); }
function esc(s) {
  return String(s == null ? "" : s).replace(/[&<>"']/g, c =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c])
  );
}
function toast(msg, kind) {
  const t = document.createElement("div");
  t.className = "toast" + (kind ? " " + kind : "");
  t.textContent = msg;
  document.body.appendChild(t);
  setTimeout(() => t.remove(), 3500);
}

// All API calls use credentials:'same-origin' — the browser sends the session
// cookie automatically. No key header is added here.
async function api(path, opts) {
  opts = opts || {};
  const headers = Object.assign({ "Content-Type": "application/json" }, opts.headers || {});
  let res;
  try {
    res = await fetch(path, {
      method: opts.method || "GET",
      headers,
      body: opts.body ? JSON.stringify(opts.body) : undefined,
      signal: opts.signal,
      credentials: "same-origin",
    });
  } catch (e) {
    throw new Error("network: " + e.message);
  }
  if (res.status === 401) { showLogin(true); throw new Error("unauthorized"); }
  let body = null;
  const txt = await res.text();
  try { body = JSON.parse(txt); } catch (e) { body = txt; }
  if (!res.ok && body && body.error && body.correlation_id) {
    const err = new Error(body.error + " (id " + body.correlation_id + ")");
    err.status = res.status; err.body = body; throw err;
  }
  if (!res.ok) { const err = new Error("HTTP " + res.status); err.status = res.status; err.body = body; throw err; }
  return body;
}

function statusPill(status) {
  const map = { running: ["ok", "running"], stopped: ["bad", "stopped"], stale: ["warn", "stale"] };
  const [cls, label] = map[status] || ["muted", status];
  return '<span class="pill ' + cls + '">' + label + "</span>";
}
function fmtJSON(obj) {
  try { return JSON.stringify(obj, null, 2); } catch (e) { return String(obj); }
}
function setPre(id, obj) { const p = el(id); if (p) p.textContent = typeof obj === "string" ? obj : fmtJSON(obj); }
function tableInto(wrapId, columns, rows, opts) {
  opts = opts || {};
  const wrap = el(wrapId);
  if (!wrap) return;
  if (!rows || !rows.length) { wrap.innerHTML = '<p class="muted small">no data</p>'; return; }
  let html = "<table><thead><tr>";
  columns.forEach(c => html += "<th>" + esc(c.label) + "</th>");
  html += "</tr></thead><tbody>";
  rows.forEach(r => {
    html += "<tr>";
    columns.forEach(c => {
      let v = r[c.key];
      if (c.render) v = c.render(r);
      const cls = c.mono ? ' class="mono"' : "";
      html += "<td" + cls + ">" + (v == null ? "" : esc(v)) + "</td>";
    });
    html += "</tr>";
  });
  html += "</tbody></table>";
  wrap.innerHTML = html;
}

// ── confirm modal (step-up for destructive actions) ──────────────────────────
function confirmDialog(title, message, requireText) {
  return new Promise(resolve => {
    const ov = document.createElement("div");
    ov.className = "overlay";
    ov.style.zIndex = "70";
    const c = document.createElement("div");
    c.className = "card login-card";
    const inp = requireText
      ? "<label>Type " + esc(requireText) + " to confirm</label><input id=\"cfText\" type=\"text\" autocomplete=\"off\">"
      : "";
    c.innerHTML =
      '<h2 style="color:var(--bad)">' + esc(title) + "</h2>" +
      '<p class="muted">' + esc(message) + "</p>" +
      inp +
      '<div class="actions" style="margin-top:14px">' +
      '<button class="danger" id="cfGo">Confirm</button>' +
      '<button class="ghost" id="cfNo">Cancel</button></div>';
    ov.appendChild(c);
    document.body.appendChild(ov);
    function done(v) { ov.remove(); resolve(v); }
    el("cfNo").onclick = () => done(false);
    el("cfGo").onclick = () => {
      if (requireText && el("cfText").value.trim().toLowerCase() !== requireText.toLowerCase()) {
        toast("Confirmation text did not match.", "bad"); return;
      }
      done(true);
    };
    if (requireText) el("cfText").focus();
  });
}

// ── login / logout ────────────────────────────────────────────────────────────
function showLogin(failed) {
  el("app").hidden = true;
  el("login").style.display = "";
  const err = el("loginErr");
  err.hidden = !failed;
  if (failed) err.textContent = "Key rejected or session expired. Try again.";
  el("key").value = "";
  el("key").focus();
  if (sseController) { sseController.abort(); sseController = null; }
}

function showDashboard() {
  el("login").style.display = "none";
  el("app").hidden = false;
  loaded.clear();
  startSSE();
  switchTab("dashboard");
}

el("loginForm").addEventListener("submit", async e => {
  e.preventDefault();
  const k = el("key").value.trim();
  if (!k) return;
  try {
    // Send the key in the POST body — not as a header or in a meta tag.
    // The server validates it and sets an HttpOnly cookie; the key is never
    // stored client-side after this call completes.
    await api("/api/login", { method: "POST", body: { key: k } });
    el("key").value = "";   // Clear immediately — don't leave it in the DOM
    showDashboard();
  } catch (err) {
    if (err.message !== "unauthorized") {
      // show the actual error (e.g. 429 rate limit)
      const loginErr = el("loginErr");
      loginErr.textContent = err.message || "Login failed.";
      loginErr.hidden = false;
    }
    // showLogin(true) is called by api() on 401 already
  }
});

el("logout").addEventListener("click", async () => {
  try {
    await api("/api/logout", { method: "POST", body: {} });
  } catch (_) { /* ignore errors — just show login */ }
  showLogin(false);
});

// ── tabs ─────────────────────────────────────────────────────────────────────
el("nav").addEventListener("click", e => {
  const b = e.target.closest("button[data-tab]"); if (!b) return;
  switchTab(b.dataset.tab);
});

function switchTab(name) {
  document.querySelectorAll("nav button[data-tab]").forEach(b =>
    b.classList.toggle("active", b.dataset.tab === name)
  );
  document.querySelectorAll(".tab").forEach(t =>
    t.classList.toggle("active", t.id === "tab-" + name)
  );
  if (!loaded.has(name)) {
    loaded.add(name);
    loadTab(name).catch(err => toast(err.message, "bad"));
  } else {
    loadTab(name).catch(() => {});
  }
}

async function loadTab(name) {
  try {
    if (name === "dashboard") await loadDashboard();
    else if (name === "lifecycle") await loadLifecycle();
    else if (name === "generation") await loadGeneration();
    else if (name === "gateway") await loadGateway();
    else if (name === "royalty") { /* loaded on button click */ }
    else if (name === "proof") await loadProof();
    else if (name === "delivery") await loadDelivery();
    else if (name === "audit") await loadAudit();
    else if (name === "logs") { /* SSE already running */ }
  } catch (e) { if (e.message !== "unauthorized") toast(e.message, "bad"); }
}

// ── dashboard ────────────────────────────────────────────────────────────────
async function loadDashboard() {
  const [sess, lc] = await Promise.all([api("/api/session"), api("/api/lifecycle/status")]);
  const m = {
    environment: sess.environment || "—",
    "gateway :8787": sess.gateway_8787 && sess.gateway_8787.up ? "up" : "down",
    "governance :8090": sess.governance_8090_up ? "up" : "down",
    "threatshield :8900": sess.threatsuite_8900_up ? "up" : "down",
  };
  el("dashGrid").innerHTML = Object.entries(m).map(([k, v]) =>
    '<div class="tile"><div class="k">' + esc(k) + '</div><div class="v ' +
    (v === "up" ? "ok" : v === "down" ? "bad" : "") + '">' + esc(v) + "</div></div>"
  ).join("");
  tableInto("dashServices",
    [{ label: "Service", key: "service" },
     { label: "Status", key: "status", render: r => statusPill(r.status) },
     { label: "PID", key: "pid", mono: true },
     { label: "Port", key: "port", mono: true },
     { label: "Port up", key: "port_up", render: r => r.port_up == null ? "—" :
       '<span class="pill ' + (r.port_up ? "ok" : "bad") + '">' + (r.port_up ? "yes" : "no") + "</span>" }],
    lc.services);
  el("footStatus").textContent = "env=" + (sess.environment || "?") + " · panel v" + (sess.version || "?");
}

// ── lifecycle ─────────────────────────────────────────────────────────────────
async function loadLifecycle() {
  const lc = await api("/api/lifecycle/status");
  tableInto("lcServices",
    [{ label: "Service", key: "service" },
     { label: "Status", key: "status", render: r => statusPill(r.status) },
     { label: "PID", key: "pid", mono: true },
     { label: "Port", key: "port", mono: true },
     { label: "Port up", key: "port_up", render: r => r.port == null ? "—" :
       '<span class="pill ' + (r.port_up ? "ok" : "bad") + '">' + (r.port_up ? "yes" : "no") + "</span>" }],
    lc.services);
  el("lcOutput").textContent = "";
}

el("tab-lifecycle").addEventListener("click", async e => {
  const b = e.target.closest("button[data-lc]"); if (!b) return;
  const action = b.dataset.lc;
  if (action === "stop" || action === "restart") {
    const ok = await confirmDialog(
      action.toUpperCase() + " all platform services",
      "This will " + action + " all 6 supervised services (governance, gateway, threatsuite, " +
      "uprs_worker, api_engineer, api_regenerator). This is disruptive.",
      action.toUpperCase()
    );
    if (!ok) return;
  }
  el("lcOutput").textContent = "running API_SUPERVISOR.SH " + action + " ...";
  try {
    const res = await api("/api/lifecycle/" + action, {
      method: "POST",
      body: action === "stop" || action === "restart" ? { confirm: true } : {},
    });
    el("lcOutput").textContent = "$ API_SUPERVISOR.SH " + action + "\n" + (res.output || fmtJSON(res));
    toast(action + " complete (rc=" + res.returncode + ")", res.returncode === 0 ? "ok" : "bad");
    await loadLifecycle();
  } catch (err) {
    if (err.message !== "unauthorized") { el("lcOutput").textContent = err.message; toast(err.message, "bad"); }
  }
});

// ── generation ────────────────────────────────────────────────────────────────
async function loadGeneration() {
  try {
    const s = await api("/api/generation/status");
    const tiles = {
      "generated APIs": s.generated_apis_count,
      "attestations": s.attestations_count,
      "qualified": (s.qualification_summary && s.qualification_summary.qualified) || 0,
      "quarantined": (s.qualification_summary && s.qualification_summary.quarantined) || 0,
      "total generated": (s.qualification_summary && s.qualification_summary.total_generated) || 0,
    };
    el("genStatus").innerHTML = Object.entries(tiles).map(([k, v]) =>
      '<div class="tile"><div class="k">' + esc(k) + '</div><div class="v">' + esc(v) + "</div></div>"
    ).join("");
    setPre("qualSummary", s.qualification_summary);
    const latest = (s.qualification_latest && s.qualification_latest.events) || [];
    tableInto("qualLatest",
      [{ label: "Slug", key: "slug", mono: true }, { label: "From", key: "from" },
       { label: "To", key: "to" }, { label: "Note", key: "note" },
       { label: "Language", key: "language" }, { label: "At", key: "at", mono: true }],
      latest);
  } catch (e) { if (e.message !== "unauthorized") toast(e.message, "bad"); }
}

el("tab-generation").addEventListener("click", async e => {
  const id = e.target.id;
  if (id === "refreshQual") { await loadGeneration(); return; }
  if (id === "genDesign") {
    const count = el("genCount").value;
    const res = await api("/api/generation/generate", { method: "POST", body: { count: parseInt(count, 10) } });
    toast("Generation started (job " + res.job + "). Watch Live Logs.", "ok");
    switchTab("logs");
  } else if (id === "genEngineer") {
    const res = await api("/api/generation/engineer", { method: "POST", body: {} });
    toast("Engineer started (job " + res.job + "). Watch Live Logs.", "ok");
    switchTab("logs");
  } else if (id === "genQualify") {
    const target = el("qualTarget").value.trim() || "all";
    const res = await api("/api/generation/qualify", { method: "POST", body: { target } });
    toast("Qualification started (job " + res.job + "). Watch Live Logs.", "ok");
    switchTab("logs");
  }
});

// ── gateway demo ──────────────────────────────────────────────────────────────
async function loadGateway() {
  try {
    const st = await api("/api/gateway/status");
    el("gwStatus").innerHTML =
      '<div class="tile"><div class="k">demo gateway :8787</div><div class="v ' +
      (st.up ? "ok" : "bad") + '">' + (st.up ? "up" : "down") + '</div><div class="sub">' +
      (st.managed_by_panel ? "panel-managed pid " + (st.pid || "?") : "external") +
      "</div></div>";
    const ac = await api("/api/gateway/audit");
    renderAudit("gwAuditView", ac);
  } catch (e) { if (e.message !== "unauthorized") toast(e.message, "bad"); }
}

el("tab-gateway").addEventListener("click", async e => {
  const id = e.target.id;
  if (id === "gwRefresh") { await loadGateway(); return; }
  if (id === "gwAudit") {
    try { const ac = await api("/api/gateway/audit"); renderAudit("gwAuditView", ac); } catch (_) {}
    return;
  }
  if (id === "gwStart") {
    try {
      const r = await api("/api/gateway/start", { method: "POST", body: {} });
      toast(r.ok ? "gateway up pid " + (r.pid || "?") : "start failed", r.ok ? "ok" : "bad");
      await loadGateway();
    } catch (e) { toast(e.message, "bad"); }
  } else if (id === "gwStop") {
    const ok = await confirmDialog(
      "Stop demo gateway",
      "This stops the panel-managed gateway on :8787. Platform services on :8000/:8090/:8900 are not affected.",
      "STOP"
    );
    if (!ok) return;
    try {
      await api("/api/gateway/stop", { method: "POST", body: { confirm: true } });
      toast("gateway stopped", "ok");
      await loadGateway();
    } catch (e) { toast(e.message, "bad"); }
  }
});

el("tab-gateway").addEventListener("click", async e => {
  const b = e.target.closest("button[data-probe]"); if (!b) return;
  const kind = b.dataset.probe;
  try {
    const r = await api("/api/gateway/probe", { method: "POST", body: { kind } });
    addProbeCard(kind, r);
  } catch (e) { if (e.message !== "unauthorized") toast(e.message, "bad"); }
});

function addProbeCard(kind, r) {
  const wrap = el("gwProbes");
  const card = document.createElement("div");
  card.className = "probe-card";
  const st = r.status || 0;
  const cls = st === 200 ? "c200" : st === 401 ? "c401" : st === 403 ? "c403" : st >= 500 ? "c5xx" : "";
  card.innerHTML =
    '<div class="head"><strong>' + esc(kind) + '</strong><div class="code ' + cls + '">' + esc(st || "—") + "</div></div>" +
    '<div class="reason">' + esc(r.reason || r.error || "") + " · " + esc(r.elapsed_ms != null ? r.elapsed_ms + " ms" : "") + "</div>" +
    "<pre>" + esc(r.body_preview || r.hint || "") + "</pre>";
  wrap.prepend(card);
}

function renderAudit(wrapId, ac) {
  if (ac.error) { el(wrapId).innerHTML = '<p class="muted small">' + esc(ac.error) + "</p>"; return; }
  const integ = ac.integrity || {};
  const summary = [
    ["total records", ac.total],
    ["integrity", integ.valid ? "valid" : "BROKEN@" + integ.broken_at],
    ["WAF blocks", (ac.by_reason || {}).waf || 0],
    ["threatshield blocks", (ac.by_reason || {}).threatshield || 0],
    ["proxy events", (ac.by_action || {})["gateway-proxy"] || 0],
    ["error events", (ac.by_action || {})["gateway-error"] || 0],
  ];
  const wrap = el(wrapId);
  let html =
    '<div class="grid" style="margin-bottom:10px">' +
    summary.map(([k, v]) =>
      '<div class="tile"><div class="k">' + esc(k) + '</div><div class="v ' +
      (k === "integrity" ? (v === "valid" ? "ok" : "bad") : "") + '">' + esc(v) + "</div></div>"
    ).join("") + "</div>";
  html += "<table><thead><tr><th>#</th><th>action</th><th>target</th><th>reason</th><th>threat</th><th>prev→hash</th><th>at</th></tr></thead><tbody>";
  (ac.recent || []).forEach((r, i) => {
    html += "<tr><td>" + (i + 1) + "</td><td>" + esc(r.action) + "</td><td class='mono'>" + esc(r.target) +
      "</td><td>" + (r.reason ? '<span class="pill ' + (r.reason === "waf" ? "bad" : "warn") + '">' + esc(r.reason) + "</span>" : "") +
      "</td><td>" + esc(r.threat_score != null ? r.threat_score : "") +
      "</td><td class='mono'>" + esc(r.previous_hash) + "→" + esc(r.event_hash) +
      "</td><td class='mono'>" + esc(r.created_at) + "</td></tr>";
  });
  html += "</tbody></table>";
  wrap.innerHTML = html;
}

// ── royalty ───────────────────────────────────────────────────────────────────
el("tab-royalty").addEventListener("click", async e => {
  const id = e.target.id;
  if (id === "royPy") {
    setPre("royPyOut", "running Sovereign + crypto demo ...");
    try { const r = await api("/api/royalty/python"); setPre("royPyOut", r); }
    catch (e) { setPre("royPyOut", e.message); }
  } else if (id === "royNode") {
    setPre("royNodeOut", "running node generate-proof ...");
    try { const r = await api("/api/royalty/node"); setPre("royNodeOut", r); }
    catch (e) { setPre("royNodeOut", e.message); }
  }
});

// ── proof ─────────────────────────────────────────────────────────────────────
async function loadProof() {
  try {
    const [tests, attest, audit, ts, qual] = await Promise.all([
      api("/api/proof/tests"), api("/api/proof/attestations"), api("/api/proof/audit-chain"),
      api("/api/proof/threatshield"), api("/api/qualification/summary"),
    ]);
    const t = tests.platform || {};
    el("proofTests").innerHTML =
      tile("platform tests", t.total) + tile("passed", t.passed, "ok") +
      tile("skipped", t.skipped, "warn") +
      tile("qualification steps", (tests.qualification_engine && tests.qualification_engine.pipeline_steps) || 12) +
      tile("regression tests", (tests.qualification_engine && tests.qualification_engine.regression_tests) || "—");
    const a = attest;
    el("proofAttest").innerHTML =
      '<div class="grid" style="margin-bottom:10px">' +
      tile("attestations", a.total) + tile("signed", a.signed, "ok") +
      tile("unsigned", a.unsigned, "warn") + tile("HMAC verified", a.verified, a.verified ? "ok" : "") +
      "</div>" +
      "<table><thead><tr><th>file</th><th>module</th><th>build time</th><th>digest</th><th>signature status</th><th>verified</th></tr></thead><tbody>" +
      (a.sample || []).map(r =>
        "<tr><td class='mono'>" + esc(r.file) + "</td><td>" + esc(r.module) +
        "</td><td class='mono'>" + esc(r.build_time) + "</td><td class='mono'>" + esc(r.artifact_digest) +
        "</td><td>" + esc(r.signature_status) + "</td><td>" +
        (r.verified == null ? "—" : '<span class="pill ' + (r.verified ? "ok" : "bad") + '">' + (r.verified ? "yes" : "no") + "</span>") +
        "</td></tr>"
      ).join("") + "</tbody></table>";
    renderAudit("proofAudit", audit);
    el("proofTs").innerHTML =
      '<div class="grid" style="margin-bottom:10px">' +
      tile("threatshield", ts.health && ts.health.status === "ok" ? "up" : "down",
           ts.health && ts.health.status === "ok" ? "ok" : "bad") +
      tile("WAF blocks", ts.gateway_waf_blocks || 0, "bad") +
      tile("threatshield blocks", ts.gateway_threatshield_blocks || 0, "warn") +
      tile("enabled", ts.enabled ? "yes" : "no", ts.enabled ? "ok" : "warn") + "</div>" +
      "<pre class='logbox'>" + esc(fmtJSON({ health: ts.health, metrics: ts.metrics })) + "</pre>";
    setPre("proofQual", qual);
  } catch (e) { if (e.message !== "unauthorized") toast(e.message, "bad"); }
}

function tile(label, v, cls) {
  return '<div class="tile"><div class="k">' + esc(label) + '</div><div class="v ' +
    (cls || "") + '">' + esc(v == null ? "—" : v) + "</div></div>";
}
el("proofRefresh").addEventListener("click", () => loadProof());

// ── delivery ──────────────────────────────────────────────────────────────────
async function loadDelivery() {
  try {
    const s = await api("/api/delivery/status");
    el("deliveryStatus").innerHTML =
      tile("customer_generation.py", s.customer_generation_present ? "present" : "missing",
           s.customer_generation_present ? "ok" : "bad") +
      tile("inventory.py", s.inventory_module_present ? "present" : "missing",
           s.inventory_module_present ? "ok" : "bad") +
      tile("generated APIs", s.generated_apis_count);
  } catch (e) { if (e.message !== "unauthorized") toast(e.message, "bad"); }
}

// ── audit ─────────────────────────────────────────────────────────────────────
async function loadAudit() {
  try {
    const a = await api("/api/audit");
    const integ = a.integrity || {};
    el("auditIntegrity").innerHTML =
      tile("panel actions", integ.total) +
      tile("chain integrity", integ.valid ? "valid" : "BROKEN", integ.valid ? "ok" : "bad");
    tableInto("auditRecords",
      [{ label: "#", key: "seq", mono: true }, { label: "time", key: "ts", mono: true },
       { label: "action", key: "action" }, { label: "target", key: "target" },
       { label: "hash", key: "event_hash", mono: true }],
      a.records);
  } catch (e) { if (e.message !== "unauthorized") toast(e.message, "bad"); }
}
el("auditRefresh").addEventListener("click", () => loadAudit());

// ── SSE log stream ─────────────────────────────────────────────────────────────
// credentials:'same-origin' is not available in EventSource; use fetch streaming
// so the session cookie is sent automatically.
function startSSE() {
  if (sseController) sseController.abort();
  sseController = new AbortController();
  fetch("/api/stream/logs", {
    signal: sseController.signal,
    credentials: "same-origin",
  })
    .then(async resp => {
      if (!resp.ok || !resp.body) return;
      const reader = resp.body.getReader();
      const dec = new TextDecoder();
      let buf = "";
      while (true) {
        const { value, done } = await reader.read();
        if (done) break;
        buf += dec.decode(value, { stream: true });
        let idx;
        while ((idx = buf.indexOf("\n\n")) !== -1) {
          const block = buf.slice(0, idx);
          buf = buf.slice(idx + 2);
          const line = block.startsWith("data: ") ? block.slice(6) : "";
          if (line) { try { appendLog(JSON.parse(line)); } catch (_) {} }
        }
      }
    })
    .catch(() => {});
}

function appendLog(e) {
  if (logsPaused) return;
  const box = el("logsBox");
  if (!box) return;
  const line = "[" + (e.ts || "") + "] " + (e.source || "") +
    (e.job ? " " + e.job : "") + ": " + (e.line || "");
  box.textContent = line + "\n" + box.textContent;
  if (box.textContent.length > 60000) box.textContent = box.textContent.slice(0, 60000);
}

el("logsToggle").addEventListener("click", () => {
  logsPaused = !logsPaused;
  el("logsToggle").textContent = logsPaused ? "resume" : "pause";
});
el("logsClear").addEventListener("click", () => { el("logsBox").textContent = ""; });

// ── boot sequence ─────────────────────────────────────────────────────────────
// Check for an existing valid session. If one exists the browser already has
// the HttpOnly cookie and the server will return 200. No key is read from the
// DOM, sessionStorage, or any other client-side store.
(async () => {
  try {
    await api("/api/session");
    // Session valid — go straight to dashboard
    showDashboard();
  } catch (e) {
    // 401 or network error — show login form (already visible by default)
    // showLogin was already called by api() on 401; call it explicitly for
    // non-401 network errors too so we always start in a consistent state.
    el("login").style.display = "";
    el("app").hidden = true;
  }
})();
