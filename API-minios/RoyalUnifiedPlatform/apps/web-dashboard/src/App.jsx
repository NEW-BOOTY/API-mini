// Copyright © 2026 Devin B. Royal. All Rights Reserved.
import React, {useState} from "react";
import {createRoot} from "react-dom/client";
import {Activity, BadgeDollarSign, FileCheck, KeyRound, ShieldCheck, Sparkles} from "lucide-react";
import "./style.css";

const API = import.meta.env.VITE_API_URL || "http://localhost:8000/api/v1";

async function jsonFetch(path, options = {}) {
  const response = await fetch(`${API}${path}`, options);
  const data = await response.json();
  if (!response.ok) throw new Error(data?.error?.message || data?.detail || "Request failed");
  return data;
}

function App() {
  const [email, setEmail] = useState("owner@example.com");
  const [password, setPassword] = useState("StrongPassword123!");
  const [token, setToken] = useState(localStorage.getItem("rup_token") || "");
  const [apiKey, setApiKey] = useState("");
  const [message, setMessage] = useState("");
  const [usage, setUsage] = useState([]);
  const [research, setResearch] = useState("");
  const [certificate, setCertificate] = useState(null);

  async function register() {
    const data = await jsonFetch("/auth/register", {method: "POST", headers: {"Content-Type": "application/json"}, body: JSON.stringify({email, password})});
    localStorage.setItem("rup_token", data.access_token);
    setToken(data.access_token);
    setMessage("Account ready");
  }

  async function login() {
    const data = await jsonFetch("/auth/login", {method: "POST", headers: {"Content-Type": "application/json"}, body: JSON.stringify({email, password})});
    localStorage.setItem("rup_token", data.access_token);
    setToken(data.access_token);
    setMessage("Signed in");
  }

  async function createKey() {
    const data = await jsonFetch("/keys", {method: "POST", headers: {"Content-Type": "application/json", Authorization: `Bearer ${token}`}, body: JSON.stringify({name: "customer-dashboard"})});
    setApiKey(data.api_key);
  }

  async function runResearch() {
    const data = await jsonFetch("/research/generate", {method: "POST", headers: {"Content-Type": "application/json", "X-API-Key": apiKey}, body: JSON.stringify({profile: "balanced", length: 16, seed: 2026})});
    setResearch(data.result);
    await loadUsage();
  }

  async function registerArtifact() {
    const data = await jsonFetch("/provenance/register", {method: "POST", headers: {"Content-Type": "application/json", "X-API-Key": apiKey}, body: JSON.stringify({artifact_id: `asset-${Date.now()}`, payload: research || "Royal platform commercial artifact"})});
    setCertificate(data.certificate);
    await loadUsage();
  }

  async function loadUsage() {
    const data = await jsonFetch("/analytics/usage", {headers: {Authorization: `Bearer ${token}`}});
    setUsage(data);
  }

  return <main>
    <header className="topbar"><strong>RoyalUnifiedPlatform</strong><span>{message}</span></header>
    <section className="hero">
      <h1>Customer SaaS Dashboard</h1>
      <p>Manage secure access, generate research assets, register provenance, and monitor metered usage from one production-ready portal.</p>
    </section>
    <section className="grid">
      <Panel icon={<ShieldCheck/>} title="Identity">
        <input value={email} onChange={event => setEmail(event.target.value)} />
        <input type="password" value={password} onChange={event => setPassword(event.target.value)} />
        <div className="actions"><button onClick={register}>Register</button><button onClick={login}>Login</button></div>
      </Panel>
      <Panel icon={<KeyRound/>} title="API Access">
        <button disabled={!token} onClick={createKey}>Issue API Key</button>
        {apiKey && <code>{apiKey}</code>}
      </Panel>
      <Panel icon={<Sparkles/>} title="Research Engine">
        <button disabled={!apiKey} onClick={runResearch}>Generate Deterministic Output</button>
        {research && <pre>{research}</pre>}
      </Panel>
      <Panel icon={<FileCheck/>} title="Provenance">
        <button disabled={!apiKey} onClick={registerArtifact}>Register Artifact</button>
        {certificate && <pre>{JSON.stringify(certificate, null, 2)}</pre>}
      </Panel>
      <Panel icon={<Activity/>} title="Usage">
        <button disabled={!token} onClick={loadUsage}>Refresh Usage</button>
        {usage.map(row => <p key={row.endpoint}>{row.endpoint}: {row.units} units</p>)}
      </Panel>
      <Panel icon={<BadgeDollarSign/>} title="Commercial Tiers">
        <p>Free, Starter, Growth, and Enterprise licensing are enforced by quota and metering policies.</p>
      </Panel>
    </section>
  </main>;
}

function Panel({icon, title, children}) {
  return <article className="panel"><div className="panel-title">{icon}<h2>{title}</h2></div>{children}</article>;
}

createRoot(document.getElementById("root")).render(<App />);
// Copyright © 2026 Devin B. Royal. All Rights Reserved.
