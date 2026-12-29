// Registro de módulos del panel. Ocultar un módulo aquí es solo visual:
// la protección real de los datos la aplican las políticas RLS de Supabase.
export type Role = "owner" | "admin" | "staff";

export const MODULES = [
  { id: "dashboard", label: "Resumen", managersOnly: false },
  { id: "orders", label: "Pedidos", managersOnly: false },
  { id: "kitchen", label: "Cocina", managersOnly: false },
  { id: "availability", label: "Disponibilidad", managersOnly: false },
  { id: "customers", label: "Clientes", managersOnly: false },
  { id: "loyalty", label: "Lealtad / Sellos", managersOnly: false },
  { id: "products", label: "Productos", managersOnly: true },
  { id: "sales", label: "Ventas", managersOnly: true },
  { id: "settings", label: "Configuración", managersOnly: true },
] as const;

export type PanelTab = (typeof MODULES)[number]["id"];

export const ROLE_LABELS: Record<Role, string> = {
  owner: "Propietario",
  admin: "Administrador",
  staff: "Personal",
};

export const visibleModules = (role: Role) =>
  MODULES.filter((m) => !m.managersOnly || role === "owner" || role === "admin");

// Una dirección desconocida o no permitida muestra el resumen.
export const resolveTab = (requested: string | undefined, role: Role): PanelTab =>
  visibleModules(role).find((m) => m.id === requested)?.id ?? "dashboard";
