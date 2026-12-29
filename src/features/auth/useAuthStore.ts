import { useCallback, useEffect, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { supabase } from "../../lib/supabase";

export type StoreRole = "owner" | "staff" | "admin";

export interface StoreMembership {
  store_id: string;
  role: StoreRole;
  store: {
    id: string;
    slug: string;
    name: string;
    accent_color: string | null;
  };
}

interface UseAuthStoreReturn {
  session: Session | null;
  memberships: StoreMembership[];
  activeStoreId: string | null;
  isPlatformAdmin: boolean;
  loading: boolean;
  error: string | null;
  retry: () => void;
  hasStoreAccess: (storeId: string) => boolean;
  setActiveStoreId: (storeId: string) => void;
  signIn: (email: string, password: string) => Promise<void>;
  signOut: () => Promise<void>;
}

export function useAuthStore(): UseAuthStoreReturn {
  const [session, setSession] = useState<Session | null>(null);
  const [memberships, setMemberships] = useState<StoreMembership[]>([]);
  const [activeStoreId, setActiveStoreIdState] = useState<string | null>(null);
  const [isPlatformAdmin, setIsPlatformAdmin] = useState(false);
  const [checkingSession, setCheckingSession] = useState(true);
  // Identifica para qué usuario (e intento) ya se cargaron las membresías.
  const [loadedKey, setLoadedKey] = useState<string | null>(null);
  const [attempt, setAttempt] = useState(0);
  const [error, setError] = useState<string | null>(null);

  const userId = session?.user.id ?? null;
  const key = userId ? `${userId}:${attempt}` : null;
  // Se deriva al renderizar: así no hay un instante con sesión y sin membresías.
  const loading = checkingSession || (key !== null && loadedKey !== key);

  useEffect(() => {
    let mounted = true;

    async function initialize() {
      const { data, error } = await supabase.auth.getSession();

      if (!mounted) return;

      if (error) setError(error.message);
      setSession(data.session);
      setCheckingSession(false);
    }

    void initialize();

    const { data: { subscription } } =
      supabase.auth.onAuthStateChange((_event, newSession) => {
        if (mounted) setSession(newSession);
      });

    return () => {
      mounted = false;
      subscription.unsubscribe();
    };
  }, []);

  useEffect(() => {
    let cancelled = false;

    async function loadMemberships() {
      setMemberships([]);
      setIsPlatformAdmin(false);
      setActiveStoreIdState(null);
      setError(null);
      setLoadedKey(null);

      if (!userId) return;

      const { data, error: membershipError } = await supabase
        .from("store_members")
        .select(`
          store_id,
          role,
          stores!inner (
            id,
            slug,
            name,
            accent_color
          )
        `)
        .eq("user_id", userId);

      if (cancelled) return;

      if (membershipError) {
        setError(membershipError.message);
        setLoadedKey(key);
        return;
      }

      const normalized = (data ?? [])
        .map((item) => {
          const store = Array.isArray(item.stores)
            ? item.stores[0]
            : item.stores;

          if (!store) return null;

          return {
            store_id: item.store_id,
            role: item.role as StoreRole,
            store,
          };
        })
        .filter((item): item is StoreMembership => item !== null);

      setMemberships(normalized);

      const { data: adminResult, error: adminError } =
        await supabase.rpc("is_platform_admin");

      if (cancelled) return;

      if (adminError) {
        setError(adminError.message);
      } else {
        setIsPlatformAdmin(adminResult === true);
      }

      setActiveStoreIdState(normalized[0]?.store_id ?? null);
      setLoadedKey(key);
    }

    void loadMemberships();

    return () => {
      cancelled = true;
    };
  }, [userId, key]);

  const retry = useCallback(() => setAttempt((n) => n + 1), []);

  const setActiveStoreId = useCallback((storeId: string) => {
    setActiveStoreIdState((current) =>
      memberships.some((item) => item.store_id === storeId)
        ? storeId
        : current
    );
  }, [memberships]);

  const hasStoreAccess = useCallback((storeId: string) => {
    return memberships.some((item) => item.store_id === storeId);
  }, [memberships]);

  const signIn = useCallback(async (email: string, password: string) => {
    setError(null);

    const { error } = await supabase.auth.signInWithPassword({
      email,
      password,
    });

    if (error) {
      setError(error.message);
      throw error;
    }
  }, []);

  const signOut = useCallback(async () => {
    const { error } = await supabase.auth.signOut();

    if (error) {
      setError(error.message);
      throw error;
    }
  }, []);

  return {
    session,
    memberships,
    activeStoreId,
    isPlatformAdmin,
    loading,
    error,
    retry,
    hasStoreAccess,
    setActiveStoreId,
    signIn,
    signOut,
  };
}
