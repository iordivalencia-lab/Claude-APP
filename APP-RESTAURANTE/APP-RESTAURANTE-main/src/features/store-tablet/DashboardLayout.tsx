import "./DashboardLayout.css";
import { useState } from "react";

export type PanelTab =
  | "dashboard"
  | "orders"
  | "kitchen"
  | "availability"
  | "customers"
  | "loyalty"
  | "products"
  | "sales"
  | "settings";

interface DashboardLayoutProps {
  storeId: string;
  storeName: string;
  accentColor?: string | null;
  userEmail: string;
  userRole: "owner" | "staff" | "admin";
  onSignOut: () => Promise<void> | void;
}

interface NavItem {
  id: PanelTab;
  label: string;
  ownerOnly?: boolean;
}

const NAV_ITEMS: NavItem[] = [
  { id: "dashboard", label: "Resumen" },
  { id: "orders", label: "Pedidos" },
  { id: "kitchen", label: "Cocina" },
  { id: "availability", label: "Disponibilidad" },
  { id: "customers", label: "Clientes" },
  { id: "loyalty", label: "Lealtad / Sellos" },
  { id: "products", label: "Productos", ownerOnly: true },
  { id: "sales", label: "Ventas", ownerOnly: true },
  { id: "settings", label: "Configuración", ownerOnly: true },
];

const PLACEHOLDERS: Partial<
  Record<PanelTab, { title: string; description: string }>
> = {
  orders: {
    title: "Pedidos",
    description: "Historial de pedidos, estados y seguimiento de órdenes.",
  },
  kitchen: {
    title: "Cocina",
    description: "Aquí construiremos el tablero de preparación de pedidos.",
  },
  availability: {
    title: "Disponibilidad",
    description: "Aquí administraremos los productos disponibles y agotados.",
  },
  customers: {
    title: "Clientes",
    description: "Directorio e historial de clientes del restaurante.",
  },
  loyalty: {
    title: "Lealtad / Sellos",
    description: "Aquí construiremos el sistema de sellos y recompensas.",
  },
  products: {
    title: "Productos",
    description: "Gestión de categorías, platillos, precios y variantes.",
  },
  sales: {
    title: "Ventas",
    description: "Indicadores de ventas, tickets y métodos de pago.",
  },
  settings: {
    title: "Configuración",
    description: "Horarios, pagos, identidad e integraciones del restaurante.",
  },
};

export function DashboardLayout({
  storeId,
  storeName,
  accentColor = "#172554",
  userEmail,
  userRole,
  onSignOut,
}: DashboardLayoutProps) {
  const [activeTab, setActiveTab] = useState<PanelTab>("dashboard");
  const [signingOut, setSigningOut] = useState(false);

  const isOwnerOrAdmin =
    userRole === "owner" || userRole === "admin";

  const visibleItems = NAV_ITEMS.filter(
    (item) => !item.ownerOnly || isOwnerOrAdmin
  );

  const activeItem = visibleItems.find(
    (item) => item.id === activeTab
  );

  async function handleSignOut() {
    try {
      setSigningOut(true);
      await onSignOut();
    } finally {
      setSigningOut(false);
    }
  }

  return (
    <div className="dashboard-shell" style={{ "--dashboard-accent": accentColor ?? "#172554" } as React.CSSProperties}>
      <aside className="dashboard-sidebar">
        <div className="dashboard-brand">
          <div className="dashboard-brand-mark">AR</div>
          <div>
            <strong>APP RESTAURANTE</strong>
            <span>Panel de gestión</span>
          </div>
        </div>

        <div className="dashboard-store">
          <span className="dashboard-section-label">RESTAURANTE</span>
          <strong>{storeName}</strong>
          <span className="dashboard-role">
            Propietario: {userRole}
          </span>
        </div>

        <nav className="dashboard-navigation">
          <span className="dashboard-section-label">MENÚ PRINCIPAL</span>

          {visibleItems.map((item) => (
            <button
              key={item.id}
              type="button"
              className={
                activeTab === item.id
                  ? "dashboard-nav-item active"
                  : "dashboard-nav-item"
              }
              onClick={() => setActiveTab(item.id)}
            >
              {item.label}
            </button>
          ))}
        </nav>

        <div className="dashboard-sidebar-footer">
          <span>Restaurante activo</span>
          <small>ID: {storeId.slice(0, 8)}</small>
        </div>
      </aside>

      <div className="dashboard-main">
        <header className="dashboard-header">
          <div>
            <span className="dashboard-header-caption">
              {storeName}
            </span>
            <h1>{activeItem?.label ?? "Panel"}</h1>
          </div>

          <div className="dashboard-account">
            <div className="dashboard-account-info">
              <strong>{userEmail}</strong>
              <span>{userRole}</span>
            </div>

            <button
              type="button"
              className="dashboard-logout"
              onClick={() => void handleSignOut()}
              disabled={signingOut}
            >
              {signingOut ? "Saliendo..." : "Cerrar sesión"}
            </button>
          </div>
        </header>

        <main className="dashboard-content">
          {activeTab === "dashboard" ? (
            <section>
              <div className="dashboard-welcome">
                <span className="dashboard-section-label">
                  CENTRO DE OPERACIONES
                </span>
                <h2>Bienvenido a {storeName}</h2>
                <p>
                  Desde aquí podrás administrar y supervisar
                  las operaciones de tu restaurante.
                </p>
              </div>

              <h3 className="dashboard-subtitle">
                Módulos de operación
              </h3>

              <div className="dashboard-module-grid">
                {[
                  {
                    id: "orders" as PanelTab,
                    title: "Pedidos",
                    description: "Consulta y seguimiento de órdenes.",
                  },
                  {
                    id: "kitchen" as PanelTab,
                    title: "Cocina",
                    description: "Control de preparación de pedidos.",
                  },
                  {
                    id: "availability" as PanelTab,
                    title: "Disponibilidad",
                    description: "Administra productos disponibles.",
                  },
                  {
                    id: "loyalty" as PanelTab,
                    title: "Lealtad",
                    description: "Sellos, clientes y recompensas.",
                  },
                ].map((module) => (
                  <button
                    key={module.id}
                    type="button"
                    className="dashboard-module-card"
                    onClick={() => setActiveTab(module.id)}
                  >
                    <strong>{module.title}</strong>
                    <span>{module.description}</span>
                    <small>Acceder →</small>
                  </button>
                ))}
              </div>

              <div className="dashboard-notice">
                <strong>Estado del sistema</strong>
                <p>
                  Autenticación y acceso al restaurante activos.
                  Los módulos operativos se implementarán
                  progresivamente.
                </p>
              </div>
            </section>
          ) : (
            <section className="dashboard-placeholder">
              <span className="dashboard-section-label">
                MÓDULO EN CONSTRUCCIÓN
              </span>
              <h2>{PLACEHOLDERS[activeTab]?.title}</h2>
              <p>{PLACEHOLDERS[activeTab]?.description}</p>
              <span className="dashboard-module-status">
                Pendiente de implementación
              </span>
            </section>
          )}
        </main>
      </div>
    </div>
  );
}


