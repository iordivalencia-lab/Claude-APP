import {
  BrowserRouter,
  Routes,
  Route,
  Navigate,
  useParams,
} from "react-router-dom";

import { useAuthStore } from "./features/auth/useAuthStore";
import { StoreRouteGuard } from "./features/auth/StoreRouteGuard";
import { DashboardLayout } from "./features/store-tablet/DashboardLayout";

import "./App.css";

function HomePage() {
  return (
    <main
      style={{
        minHeight: "100vh",
        display: "grid",
        placeItems: "center",
        padding: 24,
        fontFamily: "Arial, sans-serif",
        background: "#f3f4f6",
      }}
    >
      <section
        style={{
          background: "white",
          padding: 36,
          borderRadius: 16,
          maxWidth: 480,
          width: "100%",
          textAlign: "center",
          boxShadow: "0 8px 30px rgba(0,0,0,0.08)",
        }}
      >
        <h1>APP RESTAURANTE</h1>
        <p>Plataforma de gestión multi-restaurante.</p>
        <p style={{ color: "#64748b" }}>
          Para acceder al panel, utiliza la dirección de tu restaurante.
        </p>
      </section>
    </main>
  );
}

function StorePanelPage({
  auth,
  storeSlug,
  requestedTab,
}: {
  auth: ReturnType<typeof useAuthStore>;
  storeSlug: string;
  requestedTab?: string;
}) {
  const membership = auth.memberships.find(
    (item) => item.store.slug === storeSlug
  );

  if (!membership) {
    return null;
  }

  return (
    <DashboardLayout
      key={membership.store_id}
      storeSlug={storeSlug}
      requestedTab={requestedTab}
      storeId={membership.store_id}
      storeName={membership.store.name}
      accentColor={membership.store.accent_color}
      userEmail={auth.session?.user.email ?? ""}
      userRole={membership.role}
      onSignOut={auth.signOut}
    />
  );
}

function PanelRoute({
  auth,
}: {
  auth: ReturnType<typeof useAuthStore>;
}) {
  const { slug = "", module } = useParams<{ slug: string; module?: string }>();

  return (
    <StoreRouteGuard storeSlug={slug} auth={auth}>
      <StorePanelPage auth={auth} storeSlug={slug} requestedTab={module} />
    </StoreRouteGuard>
  );
}

function AppRoutes() {
  const auth = useAuthStore();

  return (
    <Routes>
      <Route path="/" element={<HomePage />} />

      <Route
        path="/panel/:slug/:module?"
        element={<PanelRoute auth={auth} />}
      />

      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
}

function App() {
  return (
    <BrowserRouter>
      <AppRoutes />
    </BrowserRouter>
  );
}

export default App;
