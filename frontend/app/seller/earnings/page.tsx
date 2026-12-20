"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { formatMoney } from "@/lib/format";
import { SETTLEMENT_STATUS } from "@/lib/status";
import type { Earnings, Settlement } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { ErrorBox, Loading, SuccessBox } from "@/components/States";

function EarningsView() {
  const queryClient = useQueryClient();
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  const earnings = useQuery({ queryKey: ["seller-earnings"], queryFn: () => api<Earnings>("/seller/earnings") });
  const settlements = useQuery({
    queryKey: ["seller-settlements"],
    queryFn: () => api<Settlement[]>("/seller/settlements"),
  });
  const request = useMutation({
    mutationFn: () => api<Settlement>("/seller/settlements", { method: "POST", body: JSON.stringify({}) }),
    onSuccess: () => {
      setMessage("تم إرسال طلب التسوية");
      setErrorMessage(null);
      queryClient.invalidateQueries({ queryKey: ["seller-earnings"] });
      queryClient.invalidateQueries({ queryKey: ["seller-settlements"] });
    },
    onError: (error: Error) => setErrorMessage(error.message),
  });

  if (earnings.isLoading) return <Loading />;
  if (earnings.error) return <ErrorBox message={(earnings.error as Error).message} />;

  const data = earnings.data;
  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">الأرباح والتسويات</h1>
      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
        <Card>
          <p className="text-sm text-stone-500">متاح للتسوية</p>
          <p className="text-lg font-bold text-emerald-800">{formatMoney(data?.availableMinor ?? 0)}</p>
        </Card>
        <Card>
          <p className="text-sm text-stone-500">قيد التسوية</p>
          <p className="text-lg font-bold text-stone-700">{formatMoney(data?.pendingSettlementMinor ?? 0)}</p>
        </Card>
        <Card>
          <p className="text-sm text-stone-500">إجمالي المبيعات المكتملة</p>
          <p className="text-lg font-bold text-stone-700">{formatMoney(data?.grossCompletedMinor ?? 0)}</p>
        </Card>
      </div>

      <Button className="w-fit" onClick={() => request.mutate()}
        disabled={(data?.availableMinor ?? 0) <= 0 || request.isPending}>
        طلب تسوية كامل الرصيد المتاح
      </Button>

      <h2 className="font-semibold text-stone-800">طلبات التسوية</h2>
      {settlements.isLoading ? (
        <Loading />
      ) : settlements.data?.length ? (
        <div className="flex flex-col gap-2">
          {settlements.data.map((settlement) => (
            <Card key={settlement.id} className="flex flex-wrap items-center justify-between gap-2">
              <span className="font-medium text-emerald-800">{formatMoney(settlement.amountMinor)}</span>
              <StatusBadge status={settlement.status} labels={SETTLEMENT_STATUS} />
              <span className="text-xs text-stone-500">{settlement.transferReference ?? "—"}</span>
            </Card>
          ))}
        </div>
      ) : (
        <p className="text-sm text-stone-500">لا توجد تسويات بعد.</p>
      )}
    </div>
  );
}

export default function EarningsPage() {
  return (
    <RequireAuth roles={["SELLER"]}>
      <EarningsView />
    </RequireAuth>
  );
}
