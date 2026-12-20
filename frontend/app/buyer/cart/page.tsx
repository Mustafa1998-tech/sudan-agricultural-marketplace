"use client";

import Link from "next/link";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { formatMoney } from "@/lib/format";
import { UNIT_LABELS } from "@/lib/status";
import type { Cart } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Empty, ErrorBox, Loading } from "@/components/States";

function CartView() {
  const queryClient = useQueryClient();
  const cart = useQuery({ queryKey: ["cart"], queryFn: () => api<Cart>("/cart") });

  const update = useMutation({
    mutationFn: ({ id, quantity }: { id: string; quantity: number }) =>
      api<Cart>(`/cart/items/${id}`, { method: "PUT", body: JSON.stringify({ quantity }) }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ["cart"] }),
  });
  const remove = useMutation({
    mutationFn: (id: string) => api<Cart>(`/cart/items/${id}`, { method: "DELETE" }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ["cart"] }),
  });

  if (cart.isLoading) return <Loading />;
  if (cart.error) return <ErrorBox message={(cart.error as Error).message} />;
  const data = cart.data;
  if (!data || data.items.length === 0) return <Empty label="السلة فارغة" />;

  return (
    <div className="flex flex-col gap-3">
      {update.error || remove.error ? (
        <ErrorBox message={((update.error ?? remove.error) as Error).message} />
      ) : null}
      {data.items.map((item) => (
        <Card key={item.id} className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <p className="font-medium text-stone-800">{item.name}</p>
            <p className="text-sm text-stone-500">
              {formatMoney(item.unitPriceMinor)} / {UNIT_LABELS[item.unit] ?? item.unit}
            </p>
          </div>
          <div className="flex items-center gap-2">
            <input
              type="number"
              min={1}
              defaultValue={item.quantity}
              className="w-20 rounded-md border border-stone-300 px-2 py-1 text-sm"
              onBlur={(event) => {
                const quantity = Number(event.target.value);
                if (quantity > 0 && quantity !== item.quantity) update.mutate({ id: item.id, quantity });
              }}
            />
            <span className="w-28 text-left font-medium text-emerald-800">{formatMoney(item.lineTotalMinor)}</span>
            <Button variant="danger" onClick={() => remove.mutate(item.id)} disabled={remove.isPending}>
              حذف
            </Button>
          </div>
        </Card>
      ))}
      <Card className="flex items-center justify-between">
        <span className="font-semibold">الإجمالي: {formatMoney(data.totalMinor)}</span>
        <Link href="/buyer/checkout">
          <Button>إتمام الشراء</Button>
        </Link>
      </Card>
    </div>
  );
}

export default function CartPage() {
  return (
    <RequireAuth roles={["BUYER"]}>
      <h1 className="mb-4 text-xl font-bold text-stone-800">السلة</h1>
      <CartView />
    </RequireAuth>
  );
}
