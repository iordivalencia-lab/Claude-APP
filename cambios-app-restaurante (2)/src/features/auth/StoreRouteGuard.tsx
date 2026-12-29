import type { ReactNode } from "react";
import { LoginPage } from "./LoginPage";
import type {
  StoreRole,
  StoreMembership,
} from "./useAuthStore";

interface AuthState {
  session: {
    user: {
      id: string;
    };
  } | null;
  memberships: StoreMembership[];
  isPlatformAdmin: boolean;
  loading: boolean;
  error: string | null;
  retry: () => void;
  signIn: (email: string, password: string) => Promise<void>;
  signOut: () => Promise<void>;
}

interface StoreRouteGuardProps {
  children: ReactNode;
  storeSlug: string;
  auth: AuthState;
  allowedRoles?: StoreRole[];
}

export function StoreRouteGuard({
  children,
  storeSlug,
  auth,
  allowedRoles,
}: StoreRouteGuardProps) {
  const {
    session,
    memberships,
    isPlatformAdmin,
    loading,
    error,
    retry,
    signIn,
    signOut,
  } = auth;

  if (loading) {
    return <main style={{ padding: 32 }}>Comprobando acceso...</main>;
  }

  if (!session) {
    return <LoginPage onSignIn={signIn} error={error} />;
  }

  if (memberships.length === 0 && error) {
    return (
      <main style={{ padding: 32 }}>
        <h2>No pudimos comprobar tu acceso</h2>
        <p>Revisa tu conexión a internet e inténtalo de nuevo.</p>
        <button onClick={retry}>Reintentar</button>{" "}
        <button onClick={() => void signOut()}>Cerrar sesión</button>
      </main>
    );
  }

  if (memberships.length === 0) {
    return (
      <main style={{ padding: 32 }}>
        <h2>Cuenta sin restaurante asignado</h2>
        <p>
          Tu sesión se inició correctamente, pero tu usuario
          no tiene una membresía registrada.
        </p>
        <p>Solicita al administrador que configure tu acceso.</p>
        <button onClick={() => void signOut()}>
          Cerrar sesión
        </button>
      </main>
    );
  }

  const requestedMembership = memberships.find(
    (membership) => membership.store.slug === storeSlug
  );

  if (!requestedMembership) {
    return (
      <main style={{ padding: 32 }}>
        <h2>Acceso no autorizado</h2>
        <p>No tienes acceso al restaurante solicitado.</p>
        <button onClick={() => void signOut()}>
          Cerrar sesión
        </button>
      </main>
    );
  }

  if (
    allowedRoles &&
    !allowedRoles.includes(requestedMembership.role) &&
    !isPlatformAdmin
  ) {
    return (
      <main style={{ padding: 32 }}>
        <h2>Permisos insuficientes</h2>
        <p>Tu rol no permite acceder a este módulo.</p>
      </main>
    );
  }

  return <>{children}</>;
}
