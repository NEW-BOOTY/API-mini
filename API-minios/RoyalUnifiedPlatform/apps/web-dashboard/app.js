// Copyright © 2026 Devin B. Royal. All Rights Reserved.
"use strict";

const COPYRIGHT = "Copyright © 2026 Devin B. Royal. All Rights Reserved.";
const API_BASE = window.localStorage.getItem("rup_api_base") || "http://localhost:8000/api/v1";

// ── State ──────────────────────────────────────────────────────────────────
let token = window.localStorage.getItem("rup_token") || null;
let currentUser = null;

// ── Utilities ──────────────────────────────────────────────────────────────
function requestId() { return crypto.randomUUID(); }

async function apiFetch(path, options = {}) {
  const headers = { "Content-Type": "application/json", "x-request-id": requestId(), ...(options.headers || {}) };
  if (token) headers["Authorization"] = `Bearer ${token}`;
  const res = await fetch(`${API_BASE}${path}`, { ...options, headers });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw Object.assign(new Error(data?.error?.message || res.statusText), { status: res.status, data });
  return data;
}

function showError(id, msg) { const el = document.getElementById(id); if (el) el.textContent = msg || ""; }
function clearError(id) { showError(id, ""); }

// ── Panel routing ──────────────────────────────────────────────────────────
const PANELS = ["login", "register", "dashboard", "apikeys", "usage", "billing", "compliance"];
function showPanel(name) {
  PANELS.forEach(p => document.getElementById(`panel-${p}`)?.classList.add("hidden"));
  document.getElementById(`panel-${name}`)?.classList.remove("hidden");
  document.querySelectorAll(".nav-btn").forEach(b => b.classList.remove("active"));
  const navBtn = document.getElementById(`nav-${name}`);
  if (navBtn) navBtn.classList.add("active");
}

function showApp(panel = "dashboard") {
  document.getElementById("topnav").classList.remove("hidden");
  showPanel(panel);
}

function showAuth(panel = "login") {
  document.getElementById("topnav").classList.add("hidden");
  showPanel(panel);
}

// ── Auth ───────────────────────────────────────────────────────────────────
document.getElementById("login-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  clearError("login-error");
  const email = document.getElementById("email").value.trim();
  const password = document.getElementById("password").value;
  try {
    const data = await apiFetch("/auth/login", { method: "POST", body: JSON.stringify({ email, password }) });
    token = data.access_token;
    window.localStorage.setItem("rup_token", token);
    await loadUser();
    showApp("dashboard");
    await loadDashboard();
  } catch (err) {
    showError("login-error", err.message || "Login failed");
  }
});

document.getElementById("register-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  clearError("register-error");
  const email = document.getElementById("reg-email").value.trim();
  const password = document.getElementById("reg-password").value;
  try {
    const data = await apiFetch("/auth/register", { method: "POST", body: JSON.stringify({ email, password }) });
    token = data.access_token;
    window.localStorage.setItem("rup_token", token);
    await loadUser();
    showApp("dashboard");
    await loadDashboard();
  } catch (err) {
    showError("register-error", err.message || "Registration failed");
  }
});

document.getElementById("show-register").addEventListener("click", () => showPanel("register"));
document.getElementById("show-login").addEventListener("click", () => showPanel("login"));

document.getElementById("nav-logout").addEventListener("click", () => {
  token = null;
  currentUser = null;
  window.localStorage.removeItem("rup_token");
  showAuth("login");
});

// ── Navigation ─────────────────────────────────────────────────────────────
document.getElementById("nav-dashboard").addEventListener("click", async () => { showApp("dashboard"); await loadDashboard(); });
document.getElementById("nav-apikeys").addEventListener("click", async () => { showApp("apikeys"); await loadApiKeys(); });
document.getElementById("nav-usage").addEventListener("click", async () => { showApp("usage"); await loadUsage(); });
document.getElementById("nav-billing").addEventListener("click", async () => { showApp("billing"); await loadBilling(); });
document.getElementById("nav-compliance").addEventListener("click", () => showApp("compliance"));

// ── Dashboard ──────────────────────────────────────────────────────────────
async function loadUser() {
  currentUser = await apiFetch("/me");
}

async function loadDashboard() {
  if (!currentUser) await loadUser();
  const u = currentUser;
  document.getElementById("user-email").textContent = u.email;
  document.getElementById("stat-tier").textContent = u.subscription.tier;
  document.getElementById("stat-quota").textContent = u.subscription.quota.toLocaleString();
  document.getElementById("stat-used").textContent = u.subscription.used.toLocaleString();
  document.getElementById("stat-license").textContent = u.subscription.license_mode;

  const analytics = await apiFetch("/analytics/summary").catch(() => ({}));
  document.getElementById("stat-cost").textContent = analytics.estimated_cost_usd != null
    ? `$${analytics.estimated_cost_usd.toFixed(4)}` : "—";
  document.getElementById("stat-keys").textContent = analytics.active_api_keys ?? "—";

  const pct = u.subscription.quota > 0
    ? Math.min(100, Math.round((u.subscription.used / u.subscription.quota) * 100)) : 0;
  document.getElementById("quota-bar").style.width = `${pct}%`;
  document.getElementById("quota-pct").textContent = `${pct}%`;
}

// ── API Keys ───────────────────────────────────────────────────────────────
async function loadApiKeys() {
  const data = await apiFetch("/api-keys").catch(() => ({ api_keys: [] }));
  const tbody = document.getElementById("keys-body");
  tbody.innerHTML = "";
  (data.api_keys || []).forEach(k => {
    const tr = document.createElement("tr");
    tr.innerHTML = `
      <td>${escHtml(k.name)}</td>
      <td><code>${escHtml(k.prefix)}</code></td>
      <td><span class="badge ${k.is_active ? "badge-active" : "badge-revoked"}">${k.is_active ? "Active" : "Revoked"}</span></td>
      <td>${new Date(k.created_at).toLocaleDateString()}</td>
      <td>${k.is_active ? `<button class="btn-danger" data-key-id="${escHtml(k.id)}">Revoke</button>` : "—"}</td>
    `;
    tbody.appendChild(tr);
  });
  tbody.querySelectorAll("[data-key-id]").forEach(btn => {
    btn.addEventListener("click", async () => {
      if (!confirm("Revoke this API key?")) return;
      await apiFetch(`/api-keys/${btn.dataset.keyId}`, { method: "DELETE" });
      await loadApiKeys();
    });
  });
}

document.getElementById("create-key-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  const name = document.getElementById("key-name").value.trim();
  const data = await apiFetch("/api-keys", { method: "POST", body: JSON.stringify({ name }) });
  const display = document.getElementById("new-key-display");
  display.textContent = `New API key (shown once):\n${data.api_key}`;
  display.classList.remove("hidden");
  document.getElementById("key-name").value = "";
  await loadApiKeys();
});

// ── Usage ──────────────────────────────────────────────────────────────────
async function loadUsage() {
  const data = await apiFetch("/usage-events?limit=100").catch(() => ({ usage_events: [] }));
  const tbody = document.getElementById("usage-body");
  tbody.innerHTML = "";
  (data.usage_events || []).forEach(ev => {
    const tr = document.createElement("tr");
    tr.innerHTML = `<td>${escHtml(ev.endpoint)}</td><td>${ev.units}</td><td>$${ev.cost_usd.toFixed(6)}</td><td>${new Date(ev.created_at).toLocaleString()}</td>`;
    tbody.appendChild(tr);
  });
}

document.getElementById("refresh-usage").addEventListener("click", loadUsage);

// ── Billing ────────────────────────────────────────────────────────────────
async function loadBilling() {
  const [tiersData, meData] = await Promise.all([
    apiFetch("/billing/tiers").catch(() => ({ tiers: [] })),
    apiFetch("/me").catch(() => ({})),
  ]);
  const container = document.getElementById("tier-cards");
  container.innerHTML = "";
  const currentTier = meData?.subscription?.tier;
  (tiersData.tiers || []).forEach(t => {
    const card = document.createElement("div");
    card.className = `tier-card${t.tier === currentTier ? " current" : ""}`;
    card.innerHTML = `
      <div class="tier-name">${escHtml(t.display_name)}</div>
      <div class="tier-price">${t.unit_price_usd > 0 ? `$${t.unit_price_usd}/unit` : "Free"}</div>
      <ul class="tier-features">${(t.features || []).map(f => `<li>${escHtml(f)}</li>`).join("")}</ul>
      ${t.tier !== currentTier ? `<button class="btn-primary tier-select-btn" data-tier="${escHtml(t.tier)}">Select</button>` : `<span class="badge badge-active">Current plan</span>`}
    `;
    container.appendChild(card);
  });
  container.querySelectorAll("[data-tier]").forEach(btn => {
    btn.addEventListener("click", async () => {
      if (!confirm(`Switch to ${btn.dataset.tier} plan?`)) return;
      await apiFetch("/billing/tier", { method: "POST", body: JSON.stringify({ tier: btn.dataset.tier }) });
      currentUser = null;
      await loadBilling();
    });
  });
}

// ── Compliance ─────────────────────────────────────────────────────────────
document.getElementById("export-btn").addEventListener("click", async () => {
  const result = document.getElementById("export-result");
  result.classList.add("hidden");
  const data = await apiFetch("/compliance/export").catch(err => ({ error: err.message }));
  result.textContent = JSON.stringify(data, null, 2);
  result.classList.remove("hidden");
});

// ── Helpers ────────────────────────────────────────────────────────────────
function escHtml(str) {
  return String(str).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// ── Init ───────────────────────────────────────────────────────────────────
(async function init() {
  if (token) {
    try {
      await loadUser();
      showApp("dashboard");
      await loadDashboard();
    } catch {
      token = null;
      window.localStorage.removeItem("rup_token");
      showAuth("login");
    }
  } else {
    showAuth("login");
  }
})();

console.debug(COPYRIGHT);
// Copyright © 2026 Devin B. Royal. All Rights Reserved.
