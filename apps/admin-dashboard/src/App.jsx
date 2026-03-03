import { useEffect, useState } from "react";

const API_BASE = import.meta.env.VITE_API_BASE || "http://localhost:3000";

function Metric({ label, value }) {
  return (
    <div className="metric">
      <div className="metric-label">{label}</div>
      <div className="metric-value">{value}</div>
    </div>
  );
}

function App() {
  const [queue, setQueue] = useState([]);
  const [hotspots, setHotspots] = useState([]);

  useEffect(() => {
    async function load() {
      try {
        const queueRes = await fetch(`${API_BASE}/queue?status=OPEN`);
        const queueJson = await queueRes.json();
        setQueue(queueJson.items || []);

        const hotspotRes = await fetch(`${API_BASE}/analytics/hotspots`);
        const hotspotJson = await hotspotRes.json();
        setHotspots(hotspotJson.hotspots || []);
      } catch (err) {
        console.error("dashboard_load_failed", err);
      }
    }
    load();
  }, []);

  return (
    <main className="layout">
      <h1>GrievanceFlow Operations Console</h1>

      <section className="grid">
        <Metric label="Open Queue" value={queue.length} />
        <Metric label="Hotspots" value={hotspots.length} />
        <Metric
          label="Priority Cases"
          value={queue.filter((x) => x.priority === "HIGH").length}
        />
      </section>

      <section className="panel">
        <h2>GRO Queue</h2>
        <table>
          <thead>
            <tr>
              <th>Ticket</th>
              <th>Category</th>
              <th>Priority</th>
              <th>SLA Due</th>
            </tr>
          </thead>
          <tbody>
            {queue.map((item) => (
              <tr key={item.ticketId}>
                <td>{item.ticketId}</td>
                <td>{item.category}</td>
                <td>{item.priority}</td>
                <td>{new Date((item.slaDueAt || 0) * 1000).toLocaleString()}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </section>

      <section className="panel">
        <h2>Hotspot Alerts</h2>
        <ul>
          {hotspots.map((h, idx) => (
            <li key={`${h.district}-${h.category}-${idx}`}>
              {h.district} - {h.category} - growth {h.growth}x ({h.severity})
            </li>
          ))}
        </ul>
      </section>
    </main>
  );
}

export default App;
