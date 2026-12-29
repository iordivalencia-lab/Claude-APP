import { useState, type FormEvent } from "react";
import "./LoginPage.css";

interface LoginPageProps {
  onSignIn: (email: string, password: string) => Promise<void>;
  error?: string | null;
  loading?: boolean;
}

export function LoginPage({
  onSignIn,
  error,
  loading = false,
}: LoginPageProps) {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [localError, setLocalError] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setLocalError(null);

    if (!email.trim() || !password) {
      setLocalError("Escribe tu correo y contraseña.");
      return;
    }

    try {
      setSubmitting(true);
      await onSignIn(email.trim(), password);
    } catch {
      setLocalError("No fue posible iniciar sesión. Verifica tus datos.");
    } finally {
      setSubmitting(false);
    }
  }

  const busy = submitting || loading;

  return (
    <main className="login-page">
      <section className="login-card">
        <div className="login-brand">
          <span className="login-symbol">AR</span>
          <h1>APP RESTAURANTE</h1>
          <p>Panel de operación</p>
        </div>

        <form onSubmit={handleSubmit} className="login-form">
          <label htmlFor="email">Correo electrónico</label>
          <input
            id="email"
            type="email"
            autoComplete="username"
            placeholder="tu@correo.com"
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            disabled={busy}
            required
          />

          <label htmlFor="password">Contraseña</label>
          <input
            id="password"
            type="password"
            autoComplete="current-password"
            placeholder="Tu contraseña"
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            disabled={busy}
            required
          />

          {(localError || error) && (
            <p className="login-error" role="alert">
              {localError || error}
            </p>
          )}

          <button type="submit" disabled={busy}>
            {busy ? "Iniciando sesión..." : "Iniciar sesión"}
          </button>
        </form>

        <p className="login-footer">
          Acceso exclusivo para personal autorizado.
        </p>
      </section>
    </main>
  );
}
