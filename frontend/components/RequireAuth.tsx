"use client";

import { useEffect, type ReactNode } from "react";
import { usePathname, useRouter } from "next/navigation";
import { useAuth } from "@/lib/auth";
import { ErrorBox, Loading } from "./States";

export function RequireAuth({ children, roles }: { children: ReactNode; roles?: string[] }) {
  const { user, loading } = useAuth();
  const router = useRouter();
  const pathname = usePathname();

  useEffect(() => {
    if (!loading && !user) {
      router.replace(`/login?next=${encodeURIComponent(pathname)}`);
    }
  }, [loading, user, router, pathname]);

  if (loading) return <Loading />;
  if (!user) return null;
  if (roles && roles.length > 0 && !roles.includes(user.role)) {
    return <ErrorBox message="لا تملك صلاحية الوصول إلى هذه الصفحة" />;
  }
  return <>{children}</>;
}
