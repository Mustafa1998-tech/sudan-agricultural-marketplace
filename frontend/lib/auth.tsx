"use client";

import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from "react";
import { api, getToken, setStoredUser, setToken } from "./api";
import type { AuthResponse, User } from "./types";

interface AuthContextValue {
  user: User | null;
  token: string | null;
  loading: boolean;
  login: (email: string, password: string) => Promise<User>;
  register: (payload: RegisterPayload) => Promise<User>;
  logout: () => void;
  refresh: () => Promise<void>;
}

export interface RegisterPayload {
  fullName: string;
  email: string;
  phone?: string;
  password: string;
  accountType?: string;
  businessName?: string;
  desiredRole?: string;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [token, setTokenState] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const stored = getToken();
    setTokenState(stored);
    if (!stored) {
      setLoading(false);
      return;
    }
    api<User>("/users/me")
      .then((me) => {
        setUser(me);
        setStoredUser(me);
      })
      .catch(() => {
        setToken(null);
        setStoredUser(null);
        setTokenState(null);
      })
      .finally(() => setLoading(false));
  }, []);

  const apply = useCallback((response: AuthResponse) => {
    setToken(response.accessToken);
    setTokenState(response.accessToken);
    setUser(response.user);
    setStoredUser(response.user);
    return response.user;
  }, []);

  const login = useCallback(
    async (email: string, password: string) =>
      apply(await api<AuthResponse>("/auth/login", { method: "POST", body: JSON.stringify({ email, password }) })),
    [apply]
  );

  const register = useCallback(
    async (payload: RegisterPayload) =>
      apply(await api<AuthResponse>("/auth/register", { method: "POST", body: JSON.stringify(payload) })),
    [apply]
  );

  const logout = useCallback(() => {
    setToken(null);
    setStoredUser(null);
    setTokenState(null);
    setUser(null);
  }, []);

  const refresh = useCallback(async () => {
    const me = await api<User>("/users/me");
    setUser(me);
    setStoredUser(me);
  }, []);

  return (
    <AuthContext.Provider value={{ user, token, loading, login, register, logout, refresh }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth(): AuthContextValue {
  const context = useContext(AuthContext);
  if (!context) throw new Error("useAuth must be used inside AuthProvider");
  return context;
}
