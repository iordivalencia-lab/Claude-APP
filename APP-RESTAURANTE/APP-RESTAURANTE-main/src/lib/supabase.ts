import { createClient } from "@supabase/supabase-js";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseKey) {
  throw new Error("Faltan las variables de conexión con Supabase.");
}

export const supabase = createClient(supabaseUrl, supabaseKey);

export function normalizePhone10(phone: string): string {
  return phone.replace(/\D/g, "").slice(-10);
}
