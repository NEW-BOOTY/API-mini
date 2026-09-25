// Copyright © 2026 Devin B. Royal. All Rights Reserved.
"use strict";

const COPYRIGHT = "Copyright © 2026 Devin B. Royal. All Rights Reserved.";
const API_BASE = window.localStorage.getItem("rup_api_base") || "http://localhost:8000/api/v1";

let token = window.localStorage.getItem("rup_token") || null;

function requestId() { return crypto.randomUUID(); }

async function apiFetch(path, options = {}) {
  const headers = { "Content-Type": "application/json", "x-request-id": requestId(), ...(options.headers || {}) };
  if (token) headers["Authorization"] = `Bearer ${token}`;
  const res = await fetch(`${API_BASE}${path}`, { ...options, headers });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw Object.assign(new Error(data?.error?.message || res.statusText), { status: res.status });
  return data;
}

function escHtml(str) {
  return String(str ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

function showError(id, msg) { const el = document.getElementById(id); if (el) el.textContent = msg || ""; }

const PANELS = ["login", "users", "usage", "audit", "exports"];
function showPanel(name) {
  PANELS.forEach(p => document.getElementById(`panel-${p}`)?.classList.add("hidden"));
  document.getElementById(`panel-${name}`)?.classList.remove("hidden");
  document.querySelectorAll(".nav-btn").forEach(b => b.classList.remove("active"));
  const navBtn = document.getElementById(`nav-${name}`);
  if (navBtn) navBtn.classList.add("active");
}

// ── Auth ───────────────────────────────────────────────────────────────────
document.getElementById("login-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  showError("login-error", "");
  const email = document.getElementById("email").value.trim();
  const password = document.getElementById("password").value;
  try {
    const data = await apiFetch("/auth/login", { method: "POST", body: JSON.stringify({ email, password }) });
    token = data.access_token;
    window.localStorage.setItem("rup_token", token);
    showPanel("users");
    await loadUsers();
  } catch (err) {
    showError("login-error", err.message || "Login failed");
  }
});

document.getElementById("nav-logout").addEventListener("click", () => {
  token = null;
  window.localStorage.removeItem("rup_token");
  showPanel("login");
});

// ── Navigation ─────────────────────────────────────────────────────────────
document.getElementById("nav-users").addEventListener("click", async () => { showPanel("users"); await loadUsers(); });
document.getElementById("nav-usage").addEventListener("click", async () => { showPanel("usage"); await loadUsage(); });
document.getElementById("nav-audit").addEventListener("click", async () => { showPanel("audit"); await loadAudit(); });
document.getElementById("nav-exports").addEventListener("click", async () => { showPanel("exports"); await loadExports(); });

// ── Users ──────────────────────────────────────────────────────────────────
async function loadUsers() {
  const data = await apiFetch("/admin/users").catch(() => ({ users: [] }));
  const tbody = document.getElementById("users-body");
  tbody.innerHTML = "";
  (data.users || []).forEach(u => {
    const tr = document.createElement("tr");
    tr.innerHTML = `
      <td>${escHtml(u.email)}</td>
      <td><span class="badge ${u.role === "admin" ? "badge-active" : ""}">${escHtml(u.role)}</span></td>
      <td>${escHtml(u.tenant_name)}</td>
      <td><span class="badge ${u.is_active ? "badge-active" : "badge-revoked"}">${u.is_active ? "Active" : "Inactive"}</span></td>
      <td>${new Date(u.created_at).toLocaleDateString()}</td>
    `;
    tbody.appendChild(tr);
  });
}

document.getElementById("refresh-users").addEventListener("click", loadUsers);

// ── Usage ──────────────────────────────────────────────────────────────────
async function loadUsage() {
  const data = await apiFetch("/admin/usage-summary").catch(() => ({}));
  const summary = document.getElementById("usage-summary");
  summary.innerHTML = `
    <div class="stat-card"><div class="stat-label">Total units</div><div class="stat-value">${(data.total_units || 0).toLocaleString()}</div></div>
    <div class="stat-card"><div class="stat-label">Total cost</div><div class="stat-value">$${(data.total_cost_usd || 0).toFixed(4)}</div></div>
    <div class="stat-card"><div class="stat-label">Active API keys</div><div class="stat-value">${data.active_api_keys || 0}</div></div>
  `;
  const tbody = document.getElementById("tier-body");
  tbody.innerHTML = "";
  (data.by_tier || []).forEach(row => {
    const tr = document.createElement("tr");
    tr.innerHTML = `<td>${escHtml(row.tier)}</td><td>${row.users}</td><td>${(row.units || 0).toLocaleString()}</td>`;
    tbody.appendChild(tr);
  });
}

document.getElementById("refresh-usage").addEventListener("click", loadUsage);

// ── Audit ──────────────────────────────────────────────────────────────────
async function loadAudit() {
  const data = await apiFetch("/admin/audit-events?limit=100").catch(() => ({ audit_events: [] }));
  const tbody = document.getElementById("audit-body");
  tbody.innerHTML = "";
  (data.audit_events || []).forEach(ev => {
    const tr = document.createElement("tr");
    tr.innerHTML = `
      <td>${escHtml(ev.action)}</td>
      <td>${escHtml(ev.target)}</td>
      <td>${escHtml(ev.actor_user_id || "—")}</td>
      <td><code>${escHtml(ev.request_id)}</code></td>
      <td>${new Date(ev.created_at).toLocaleString()}</td>
    `;
    tbody.appendChild(tr);
  });
}

document.getElementById("refresh-audit").addEventListener("click", loadAudit);

// ── Exports ────────────────────────────────────────────────────────────────
async function loadExports() {
  const data = await apiFetch("/admin/compliance-exports?limit=100").catch(() => ({ exports: [] }));
  const tbody = document.getElementById("exports-body");
  tbody.innerHTML = "";
  (data.exports || []).forEach(ex => {
    const tr = document.createElement("tr");
    tr.innerHTML = `
      <td><code>${escHtml(ex.id.slice(0, 8))}…</code></td>
      <td><code>${escHtml(ex.tenant_id.slice(0, 8))}…</code></td>
      <td>${escHtml(ex.export_type)}</td>
      <td><code>${escHtml(ex.signature.slice(0, 16))}…</code></td>
      <td>${new Date(ex.created_at).toLocaleString()}</td>
    `;
    tbody.appendChild(tr);
  });
}

document.getElementById("refresh-exports").addEventListener("click", loadExports);

// ── Init ───────────────────────────────────────────────────────────────────
(async function init() {
  if (token) {
    try {
      showPanel("users");
      await loadUsers();
    } catch {
      token = null;
      window.localStorage.removeItem("rup_token");
      showPanel("login");
    }
  } else {
    showPanel("login");
  }
})();

console.debug(COPYRIGHT);
// Copyright © 2026 Devin B. Royal. All Rights Reserved.
