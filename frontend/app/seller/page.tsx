"use client";

import Link from "next/link";
import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { formatMoney } from "@/lib/format";
import { ORDER_STATUS, SELLER_STATUS } from "@/lib/status";
import type { Earnings, Page, SellerOrder, SellerProfile } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Card } from "@/components/ui/Card";

const links = [
  { href: "/seller/onboarding", label: "بيانات البائع والاعتماد" },
  { href: "/seller/farm-store", label: "المزارع والمتجر" },
  { href: "/seller/products", label: "المنتجات والمخزون" },
  { href: "/seller/orders", label: "الطلبات" },
  { href: "/seller/earnings", label: "الأرباح والتسويات" },
];

function SellerDashboard() {
  const { user } = useAuth();
  const profile = useQuery({
    queryKey: ["seller-profile"],
    queryFn: () => api<SellerProfile>("/seller/profile"),
    retry: false,
  });
  const earnings = useQuery({ queryKey: ["seller-earnings"], queryFn: () => api<Earnings>("/seller/earnings") });
  const orders = useQuery({
    queryKey: ["seller-orders", "recent"],
    queryFn: () => api<Page<SellerOrder>>("/seller/orders?size=5"),
  });

  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">لوحة البائع — {user?.fullName}</h1>
      <Card>
        {profile.isLoading ? (
          <p className="text-sm text-stone-500">جارٍ التحميل…</p>
        ) : profile.error ? (
          <div className="flex flex-wrap items-center justify-between gap-2">
            <p className="text-sm text-stone-600">لم تكمل بيانات البائع بعد.</p>
            <Link href="/seller/onboarding" className="text-sm text-emerald-700 hover:underline">
              ابدأ الآن ←
            </Link>
          </div>
        ) : (
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <p className="font-medium text-stone-800">{profile.data?.businessName}</p>
              <p className="text-sm text-stone-500">{profile.data?.city}</p>
            </div>
            <StatusBadge status={profile.data?.status ?? ""} labels={SELLER_STATUS} />
          </div>
        )}
      </Card>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        {links.map((link) => (
          <Link key={link.href} href={link.href}>
            <Card className="transition hover:border-emerald-300">{link.label}</Card>
          </Link>
        ))}
      </div>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        <Card>
          <p className="text-sm text-stone-500">الرصيد المتاح</p>
          <p className="text-lg font-bold text-emerald-800">{formatMoney(earnings.data?.availableMinor ?? 0)}</p>
        </Card>
        <Card>
          <p className="text-sm text-stone-500">مستحقات قيد التسوية</p>
          <p className="text-lg font-bold text-stone-700">{formatMoney(earnings.data?.pendingSettlementMinor ?? 0)}</p>
        </Card>
        <Card>
          <p className="text-sm text-stone-500">طلبات مكتملة</p>
          <p className="text-lg font-bold text-stone-700">{earnings.data?.completedOrdersCount ?? 0}</p>
        </Card>
      </div>
      <h2 className="font-semibold text-stone-800">آخر الطلبات</h2>
      {orders.data?.content.length ? (
        <div className="flex flex-col gap-2">
          {orders.data.content.map((order) => (
            <Card key={order.id} className="flex flex-wrap items-center justify-between gap-2">
              <span className="text-sm text-stone-500">{order.storeName}</span>
              <StatusBadge status={order.status} labels={ORDER_STATUS} />
              <span className="font-medium text-emerald-800">{formatMoney(order.subtotalMinor)}</span>
            </Card>
          ))}
        </div>
      ) : (
        <p className="text-sm text-stone-500">لا توجد طلبات بعد.</p>
      )}
    </div>
  );
}

export default function SellerPage() {
  return (
    <RequireAuth roles={["SELLER"]}>
      <SellerDashboard />
    </RequireAuth>
  );
}
