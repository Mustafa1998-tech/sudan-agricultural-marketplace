"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import type { Cart } from "@/lib/types";

function NavLink({ href, children }: { href: string; children: React.ReactNode }) {
  return (
    <Link href={href} className="whitespace-nowrap rounded-md px-2 py-1 text-sm text-stone-700 hover:bg-emerald-50 hover:text-emerald-800">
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
    <header className="border-b border-stone-200 bg-white">
      <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-x-3 gap-y-2 px-4 py-3">
        <Link href="/" className="text-lg font-bold text-emerald-800 whitespace-nowrap">
          سوق السودان الزراعي
        </Link>
        <nav className="flex flex-1 flex-wrap items-center gap-1 overflow-x-auto">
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
              <Link href="/notifications" className="rounded-md border border-stone-200 px-2 py-1 text-sm hover:bg-stone-50">
                الإشعارات{unread?.count ? ` (${unread.count})` : ""}
              </Link>
              <span className="hidden text-sm text-stone-500 sm:inline">{user.fullName}</span>
              <button onClick={handleLogout} className="rounded-md bg-stone-800 px-3 py-1 text-sm text-white hover:bg-stone-700">
                خروج
              </button>
            </>
          ) : (
            <>
              <Link href="/login" className="rounded-md border border-emerald-700 px-3 py-1 text-sm text-emerald-800 hover:bg-emerald-50">
                دخول
              </Link>
              <Link href="/register" className="rounded-md bg-emerald-700 px-3 py-1 text-sm text-white hover:bg-emerald-800">
                تسجيل
              </Link>
            </>
          )}
        </div>
      </div>
    </header>
  );
}
