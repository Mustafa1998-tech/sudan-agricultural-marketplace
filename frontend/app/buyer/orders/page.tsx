"use client";

import Link from "next/link";
import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { formatDate, formatMoney } from "@/lib/format";
import { ORDER_STATUS } from "@/lib/status";
import type { Page, ParentOrder } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Card } from "@/components/ui/Card";
import { Empty, ErrorBox, Loading } from "@/components/States";

function OrdersView() {
  const orders = useQuery({ queryKey: ["orders"], queryFn: () => api<Page<ParentOrder>>("/orders?size=50") });

  if (orders.isLoading) return <Loading />;
  if (orders.error) return <ErrorBox message={(orders.error as Error).message} />;
  if (!orders.data || orders.data.content.length === 0) return <Empty label="لا توجد طلبات بعد" />;

  return (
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
  );
}

export default function OrdersPage() {
  return (
    <RequireAuth roles={["BUYER"]}>
      <h1 className="mb-4 text-xl font-bold text-stone-800">طلباتي</h1>
      <OrdersView />
    </RequireAuth>
  );
}
