"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import type { Cart } from "@/lib/types";

function NavLink({ href, children }: { href: string; children: React.ReactNode }) {
  const pathname = usePathname();
  const active = href === "/" ? pathname === "/" : pathname.startsWith(href);
  return (
    <Link
      href={href}
      aria-current={active ? "page" : undefined}
      className={`whitespace-nowrap rounded-md px-2 py-1 text-sm transition ${
        active ? "bg-emerald-50 font-medium text-emerald-800" : "text-stone-700 hover:bg-emerald-50 hover:text-emerald-800"
      }`}
    >
      {children}
    </Link>
  );
}

export function Header() {
  const { user, logout } = useAuth();
  const router = useRouter();
  const queryClient = useQueryClient();

  const { data: cart } = useQuery({
    queryKey: ["cart"],
    queryFn: () => api<Cart>("/cart"),
    enabled: !!user && user.role === "BUYER",
  });

  const { data: unread } = useQuery({
    queryKey: ["notifications-unread"],
    queryFn: () => api<{ count: number }>("/notifications/unread-count"),
    enabled: !!user,
  });

  const handleLogout = () => {
    logout();
    queryClient.clear();
    router.push("/");
  };

  return (
    <header className="sticky top-0 z-40 border-b border-stone-200 bg-white/95 backdrop-blur">
      <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-x-3 gap-y-2 px-4 py-3">
        <Link href="/" className="whitespace-nowrap text-lg font-bold text-emerald-800">
          سوق السودان الزراعي
        </Link>
        <nav className="flex flex-1 flex-wrap items-center gap-1 overflow-x-auto" aria-label="التنقل الرئيسي">
          <NavLink href="/">الرئيسية</NavLink>
          <NavLink href="/search">المنتجات</NavLink>
          <NavLink href="/stores">المتاجر</NavLink>
          {user?.role === "BUYER" && (
            <>
              <NavLink href="/buyer">حسابي</NavLink>
              <NavLink href="/buyer/orders">طلباتي</NavLink>
              <NavLink href="/buyer/cart">السلة{cart?.itemCount ? ` (${cart.itemCount})` : ""}</NavLink>
            </>
          )}
          {user?.role === "SELLER" && (
            <>
              <NavLink href="/seller">لوحة البائع</NavLink>
              <NavLink href="/seller/products">منتجاتي</NavLink>
              <NavLink href="/seller/orders">طلباتي</NavLink>
              <NavLink href="/seller/earnings">أرباحي</NavLink>
            </>
          )}
          {user?.role === "OPERATIONS_ADMIN" && <NavLink href="/admin/ops">لوحة العمليات</NavLink>}
          {user?.role === "FINANCIAL_ADMIN" && <NavLink href="/admin/finance">لوحة المالية</NavLink>}
          {user?.role === "PLATFORM_ADMIN" && <NavLink href="/admin/platform">لوحة المنصة</NavLink>}
        </nav>
        <div className="flex items-center gap-2">
          {user ? (
            <>
              <Link
                href="/notifications"
                className="rounded-md border border-stone-200 px-2 py-1 text-sm transition hover:bg-stone-50"
              >
                الإشعارات{unread?.count ? ` (${unread.count})` : ""}
              </Link>
              <span className="hidden text-sm text-stone-500 sm:inline">{user.fullName}</span>
              <button
                onClick={handleLogout}
                className="rounded-md bg-stone-800 px-3 py-1 text-sm text-white transition hover:bg-stone-700"
              >
                خروج
              </button>
            </>
          ) : (
            <>
              <Link
                href="/login"
                className="rounded-md border border-emerald-700 px-3 py-1 text-sm text-emerald-800 transition hover:bg-emerald-50"
              >
                دخول
              </Link>
              <Link
                href="/register"
                className="rounded-md bg-emerald-700 px-3 py-1 text-sm text-white transition hover:bg-emerald-800"
              >
                تسجيل
              </Link>
            </>
          )}
        </div>
      </div>
    </header>
  );
}
