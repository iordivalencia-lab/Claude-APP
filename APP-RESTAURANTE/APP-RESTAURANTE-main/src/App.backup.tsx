import { useEffect, useState } from "react";
import { supabase } from "./lib/supabase";
import "./App.css";

function App() {
  const [status, setStatus] = useState("Comprobando conexión...");
  const [connected, setConnected] = useState<boolean | null>(null);

  useEffect(() => {
    async function testConnection() {
      const { error } = await supabase
        .from("stores")
        .select("id")
        .limit(1);

      if (error) {
        setStatus(`Error de conexión: ${error.message}`);
        setConnected(false);
        return;
      }

      setStatus("Conexión con Supabase establecida correctamente.");
      setConnected(true);
    }

    testConnection();
  }, []);

  return (
    <main style={{
      minHeight: "100vh",
      display: "grid",
      placeItems: "center",
      background: "#f3f4f6",
      fontFamily: "Arial, sans-serif",
      padding: 24
    }}>
      <section style={{
        background: "white",
        padding: 36,
        borderRadius: 16,
        maxWidth: 480,
        width: "100%",
        textAlign: "center",
        boxShadow: "0 8px 30px rgba(0,0,0,0.08)"
      }}>
        <h1>APP RESTAURANTE</h1>
        <p>Panel de administración</p>
        <h3 style={{
          color: connected === null
            ? "#64748b"
            : connected
              ? "#15803d"
              : "#dc2626"
        }}>
          {status}
        </h3>
      </section>
    </main>
  );
}

export default App;
