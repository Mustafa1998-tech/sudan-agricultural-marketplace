"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api, qs } from "@/lib/api";
import { formatMoney } from "@/lib/format";
import { ORDER_STATUS } from "@/lib/status";
import type { Page, SellerOrder } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Input, Select } from "@/components/ui/Input";
import { Empty, ErrorBox, Loading, SuccessBox } from "@/components/States";

const STATUSES = ["", "PENDING", "ACCEPTED", "AWAITING_PAYMENT", "PAID", "PREPARING", "READY_FOR_DELIVERY", "IN_DELIVERY", "COMPLETED", "DISPUTED", "REJECTED", "CANCELLED"];

function SellerOrdersView() {
  const queryClient = useQueryClient();
  const [status, setStatus] = useState("");
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [rejectFor, setRejectFor] = useState<string | null>(null);
  const [rejectReason, setRejectReason] = useState("");

  const orders = useQuery({
    queryKey: ["seller-orders", status],
    queryFn: () => api<Page<SellerOrder>>(`/seller/orders${qs({ status, size: 50 })}`),
  });

  const action = useMutation({
    mutationFn: ({ id, action, body }: { id: string; action: string; body?: unknown }) =>
      api<SellerOrder>(`/seller/orders/${id}/${action}`, {
        method: "POST",
        body: body ? JSON.stringify(body) : undefined,
      }),
    onSuccess: () => {
      setRejectFor(null);
      setRejectReason("");
      setMessage("تم تنفيذ الإجراء");
      setErrorMessage(null);
      queryClient.invalidateQueries({ queryKey: ["seller-orders"] });
    },
    onError: (error: Error) => {
      setMessage(null);
      setErrorMessage(error.message);
    },
  });

  return (
    <div className="flex flex-col gap-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h1 className="text-xl font-bold text-stone-800">طلبات البائع</h1>
        <Select value={status} onChange={(event) => setStatus(event.target.value)} className="w-56">
          {STATUSES.map((value) => (
            <option key={value} value={value}>
              {value ? ORDER_STATUS[value] ?? value : "كل الحالات"}
            </option>
          ))}
        </Select>
      </div>
      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      {orders.isLoading ? (
        <Loading />
      ) : orders.error ? (
        <ErrorBox message={(orders.error as Error).message} />
      ) : orders.data?.content.length ? (
        <div className="flex flex-col gap-2">
          {orders.data.content.map((order) => (
            <Card key={order.id} className="flex flex-col gap-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="font-medium text-stone-800">{order.storeName}</p>
                  <p className="text-xs text-stone-500">
                    {order.buyerName} · {order.deliveryCity} — {order.deliveryAddress}
                  </p>
                </div>
                <StatusBadge status={order.status} labels={ORDER_STATUS} />
                <span className="font-medium text-emerald-800">{formatMoney(order.subtotalMinor)}</span>
              </div>
              <ul className="text-sm text-stone-600">
                {order.items.map((item) => (
                  <li key={item.id}>
                    {item.productName} × {item.quantity} {item.unit} — {formatMoney(item.lineTotalMinor)}
                  </li>
                ))}
              </ul>
              <div className="flex flex-wrap gap-2">
                {order.status === "PENDING" && (
                  <>
                    <Button onClick={() => action.mutate({ id: order.id, action: "accept" })}>قبول</Button>
                    <Button variant="danger" onClick={() => setRejectFor(rejectFor === order.id ? null : order.id)}>
                      رفض
                    </Button>
                  </>
                )}
                {order.status === "PAID" && (
                  <Button onClick={() => action.mutate({ id: order.id, action: "preparing" })}>بدء التجهيز</Button>
                )}
                {order.status === "PREPARING" && (
                  <Button onClick={() => action.mutate({ id: order.id, action: "ready" })}>جاهز للتسليم</Button>
                )}
                {order.status === "READY_FOR_DELIVERY" && (
                  <Button onClick={() => action.mutate({ id: order.id, action: "in-delivery" })}>بدء التسليم</Button>
                )}
              </div>
              {rejectFor === order.id ? (
                <div className="flex flex-col gap-2 rounded-md bg-stone-50 p-3 sm:flex-row">
                  <Input placeholder="سبب الرفض (إلزامي)" value={rejectReason}
                    onChange={(event) => setRejectReason(event.target.value)} className="flex-1" />
                  <Button variant="danger" disabled={!rejectReason.trim() || action.isPending}
                    onClick={() => action.mutate({ id: order.id, action: "reject", body: { reason: rejectReason } })}>
                    تأكيد الرفض
                  </Button>
                </div>
              ) : null}
            </Card>
          ))}
        </div>
      ) : (
        <Empty label="لا توجد طلبات" />
      )}
    </div>
  );
}

export default function SellerOrdersPage() {
  return (
    <RequireAuth roles={["SELLER"]}>
      <SellerOrdersView />
    </RequireAuth>
  );
}
