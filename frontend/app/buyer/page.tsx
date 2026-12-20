"use client";

import Link from "next/link";
import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { formatDate, formatMoney } from "@/lib/format";
import { ORDER_STATUS } from "@/lib/status";
import type { Page, ParentOrder } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Card } from "@/components/ui/Card";

const links = [
  { href: "/buyer/orders", label: "طلباتي" },
  { href: "/buyer/cart", label: "السلة" },
  { href: "/buyer/profile", label: "الملف الشخصي والعناوين" },
  { href: "/notifications", label: "الإشعارات" },
];

function BuyerDashboard() {
  const { user } = useAuth();
  const orders = useQuery({
    queryKey: ["orders"],
    queryFn: () => api<Page<ParentOrder>>("/orders?size=5"),
  });

  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">مرحباً {user?.fullName}</h1>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        {links.map((link) => (
          <Link key={link.href} href={link.href}>
            <Card className="transition hover:border-emerald-300">{link.label}</Card>
          </Link>
        ))}
      </div>
      <h2 className="font-semibold text-stone-800">آخر الطلبات</h2>
      {orders.data?.content.length ? (
        <div className="flex flex-col gap-2">
          {orders.data.content.map((order) => (
            <Link key={order.id} href={`/buyer/orders/${order.id}`}>
              <Card className="flex flex-wrap items-center justify-between gap-2 transition hover:border-emerald-300">
                <span className="text-sm text-stone-500">طلب {order.id.slice(0, 8)}</span>
                <StatusBadge status={order.status} labels={ORDER_STATUS} />
                <span className="font-medium text-emerald-800">{formatMoney(order.totalMinor)}</span>
                <span className="text-xs text-stone-400">{formatDate(order.createdAt)}</span>
              </Card>
            </Link>
          ))}
        </div>
      ) : (
        <p className="text-sm text-stone-500">لا توجد طلبات بعد.</p>
      )}
    </div>
  );
}

export default function BuyerPage() {
  return (
    <RequireAuth roles={["BUYER"]}>
      <BuyerDashboard />
    </RequireAuth>
  );
}
