// Copyright © 2026 Devin B. Royal. All Rights Reserved.
import React, {useState} from "react";
import {createRoot} from "react-dom/client";
import {Download, HeartPulse, Shield, Users} from "lucide-react";
import "./style.css";

const API = import.meta.env.VITE_API_URL || "http://localhost:8000/api/v1";

async function api(path, token) {
  const response = await fetch(`${API}${path}`, {headers: {Authorization: `Bearer ${token}`}});
  const data = await response.json();
  if (!response.ok) throw new Error(data?.error?.message || data?.detail || "Request failed");
  return data;
}

function App() {
  const [token, setToken] = useState(localStorage.getItem("rup_token") || "");
  const [users, setUsers] = useState([]);
  const [events, setEvents] = useState([]);
  const [health, setHealth] = useState(null);

  async function loadUsers() { setUsers(await api("/admin/users", token)); }
  async function loadEvents() { setEvents(await api("/compliance/audit-events", token)); }
  async function exportEvents() { setEvents((await api("/compliance/export", token)).events); }
  async function loadHealth() { setHealth(await api("/health", token)); }

  return <main>
    <header><strong>Royal Admin Console</strong><input placeholder="Admin bearer token" value={token} onChange={event => setToken(event.target.value)} /></header>
    <section className="toolbar">
      <button onClick={loadUsers}><Users/> Users</button>
      <button onClick={loadEvents}><Shield/> Audit Events</button>
      <button onClick={exportEvents}><Download/> Export</button>
      <button onClick={loadHealth}><HeartPulse/> Health</button>
    </section>
    <section className="layout">
      <article><h2>Users</h2>{users.map(user => <p key={user.id}>{user.email} · {user.role} · {String(user.active)}</p>)}</article>
      <article><h2>Audit</h2>{events.map((event, index) => <p key={event.id || index}>{event.action} · {event.resource} · {event.outcome}</p>)}</article>
      <article><h2>Health</h2>{health && <pre>{JSON.stringify(health, null, 2)}</pre>}</article>
    </section>
  </main>;
}

createRoot(document.getElementById("root")).render(<App />);
// Copyright © 2026 Devin B. Royal. All Rights Reserved.
