"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api, qs } from "@/lib/api";
import { formatMoney } from "@/lib/format";
import { PAYMENT_STATUS, SETTLEMENT_STATUS } from "@/lib/status";
import type { LedgerEntry, LedgerSummary, Page, Payment, Settlement } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Input, Select } from "@/components/ui/Input";
import { Empty, ErrorBox, Loading, SuccessBox } from "@/components/States";

function FinanceView() {
  const queryClient = useQueryClient();
  const [paymentStatus, setPaymentStatus] = useState("PENDING_VERIFICATION");
  const [settlementStatus, setSettlementStatus] = useState("REQUESTED");
  const [reason, setReason] = useState("");
  const [transfer, setTransfer] = useState<Record<string, { reference: string; method: string }>>({});
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  const payments = useQuery({
    queryKey: ["finance-payments", paymentStatus],
    queryFn: () => api<Page<Payment>>(`/finance/payments${qs({ status: paymentStatus, size: 50 })}`),
  });
  const settlements = useQuery({
    queryKey: ["finance-settlements", settlementStatus],
    queryFn: () => api<Page<Settlement>>(`/finance/settlements${qs({ status: settlementStatus, size: 50 })}`),
  });
  const ledger = useQuery({
    queryKey: ["finance-ledger"],
    queryFn: () => api<Page<LedgerEntry>>("/finance/ledger?size=25"),
  });
  const summary = useQuery({
    queryKey: ["finance-ledger-summary"],
    queryFn: () => api<LedgerSummary>("/finance/ledger/summary"),
  });

  const action = useMutation({
    mutationFn: ({ path, body }: { path: string; body?: unknown }) =>
      api(path, { method: "POST", body: body ? JSON.stringify(body) : undefined }),
    onSuccess: () => {
      setMessage("تم تنفيذ الإجراء");
      setErrorMessage(null);
      setReason("");
      queryClient.invalidateQueries({ queryKey: ["finance-payments"] });
      queryClient.invalidateQueries({ queryKey: ["finance-settlements"] });
      queryClient.invalidateQueries({ queryKey: ["finance-ledger"] });
      queryClient.invalidateQueries({ queryKey: ["finance-ledger-summary"] });
    },
    onError: (error: Error) => {
      setMessage(null);
      setErrorMessage(error.message);
    },
  });

  const openReceipt = async (paymentId: string) => {
    try {
      const result = await api<{ url: string }>(`/finance/payments/${paymentId}/receipt-url`);
      window.open(result.url, "_blank", "noopener");
    } catch (error) {
      setErrorMessage((error as Error).message);
    }
  };

  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">لوحة المالية</h1>
      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      <Card className="flex flex-col gap-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="font-semibold text-stone-800">مراجعة إيصالات الدفع</h2>
          <Select value={paymentStatus} onChange={(event) => setPaymentStatus(event.target.value)} className="w-56">
            {Object.keys(PAYMENT_STATUS).map((status) => (
              <option key={status} value={status}>
                {PAYMENT_STATUS[status]}
              </option>
            ))}
          </Select>
        </div>
        <Input placeholder="سبب الرفض (يُستخدم عند الرفض)" value={reason} onChange={(event) => setReason(event.target.value)} className="max-w-md" />
        {payments.isLoading ? (
          <Loading />
        ) : payments.data?.content.length ? (
          payments.data.content.map((payment) => (
            <div key={payment.id} className="flex flex-wrap items-center justify-between gap-2 rounded-md bg-stone-50 px-3 py-2">
              <div>
                <p className="text-sm font-medium">طلب {payment.parentOrderId.slice(0, 8)} · محاولة {payment.attemptNo}</p>
                <p className="text-xs text-stone-500">
                  {formatMoney(payment.amountMinor)} · مرجع: {payment.externalReference ?? "—"}
                </p>
              </div>
              <StatusBadge status={payment.status} labels={PAYMENT_STATUS} />
              <div className="flex flex-wrap gap-1">
                {payment.receiptUrl ? (
                  <Button variant="ghost" onClick={() => openReceipt(payment.id)}>
                    عرض الإيصال
                  </Button>
                ) : null}
                {payment.status === "PENDING_VERIFICATION" ? (
                  <>
                    <Button onClick={() => action.mutate({ path: `/finance/payments/${payment.id}/verify` })}>اعتماد</Button>
                    <Button variant="danger" disabled={!reason.trim()}
                      onClick={() => action.mutate({ path: `/finance/payments/${payment.id}/reject`, body: { reason } })}>
                      رفض
                    </Button>
                  </>
                ) : null}
              </div>
            </div>
          ))
        ) : (
          <Empty label="لا توجد مدفوعات في هذه الحالة" />
        )}
      </Card>

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">دفتر الأستاذ</h2>
        {summary.data ? (
          <p className={`text-sm ${summary.data.balanced ? "text-emerald-700" : "text-red-700"}`}>
            مدين: {formatMoney(summary.data.totalDebits)} · دائن: {formatMoney(summary.data.totalCredits)} ·{" "}
            {summary.data.balanced ? "متوازن ✓" : "غير متوازن ✗"}
          </p>
        ) : null}
        {ledger.isLoading ? (
          <Loading />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[640px] text-sm">
              <thead className="text-stone-500">
                <tr>
                  <th className="p-1 text-right">الحساب</th>
                  <th className="p-1 text-right">مدين</th>
                  <th className="p-1 text-right">دائن</th>
                  <th className="p-1 text-right">الوصف</th>
                </tr>
              </thead>
              <tbody>
                {(ledger.data?.content ?? []).map((entry) => (
                  <tr key={entry.id} className="border-t border-stone-100">
                    <td className="p-1 font-mono text-xs">{entry.accountCode}</td>
                    <td className="p-1">{entry.debitMinor ? formatMoney(entry.debitMinor) : "—"}</td>
                    <td className="p-1">{entry.creditMinor ? formatMoney(entry.creditMinor) : "—"}</td>
                    <td className="p-1 text-xs text-stone-500">{entry.description}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <Card className="flex flex-col gap-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="font-semibold text-stone-800">التسويات</h2>
          <Select value={settlementStatus} onChange={(event) => setSettlementStatus(event.target.value)} className="w-56">
            {Object.keys(SETTLEMENT_STATUS).map((status) => (
              <option key={status} value={status}>
                {SETTLEMENT_STATUS[status]}
              </option>
            ))}
          </Select>
        </div>
        {settlements.isLoading ? (
          <Loading />
        ) : settlements.data?.content.length ? (
          settlements.data.content.map((settlement) => (
            <div key={settlement.id} className="flex flex-col gap-2 rounded-md bg-stone-50 px-3 py-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="text-sm font-medium">{settlement.sellerName ?? settlement.sellerId.slice(0, 8)}</p>
                  <p className="text-xs text-stone-500">{formatMoney(settlement.amountMinor)}</p>
                </div>
                <StatusBadge status={settlement.status} labels={SETTLEMENT_STATUS} />
                <div className="flex flex-wrap gap-1">
                  {settlement.status === "REQUESTED" ? (
                    <>
                      <Button onClick={() => action.mutate({ path: `/finance/settlements/${settlement.id}/approve` })}>
                        اعتماد
                      </Button>
                      <Button variant="danger" disabled={!reason.trim()}
                        onClick={() => action.mutate({ path: `/finance/settlements/${settlement.id}/reject`, body: { reason } })}>
                        رفض
                      </Button>
                    </>
                  ) : null}
                  {settlement.status === "APPROVED" ? (
                    <Button onClick={() => action.mutate({ path: `/finance/settlements/${settlement.id}/process` })}>
                      بدء التنفيذ
                    </Button>
                  ) : null}
                </div>
              </div>
              {settlement.status === "PROCESSING" ? (
                <div className="flex flex-col gap-2 sm:flex-row">
                  <Input placeholder="مرجع التحويل البنكي" value={transfer[settlement.id]?.reference ?? ""}
                    onChange={(event) =>
                      setTransfer({
                        ...transfer,
                        [settlement.id]: { reference: event.target.value, method: transfer[settlement.id]?.method ?? "BANK_TRANSFER" },
                      })
                    }
                    className="flex-1" />
                  <Select value={transfer[settlement.id]?.method ?? "BANK_TRANSFER"}
                    onChange={(event) =>
                      setTransfer({
                        ...transfer,
                        [settlement.id]: { reference: transfer[settlement.id]?.reference ?? "", method: event.target.value },
                      })
                    }
                    className="sm:w-44">
                    <option value="BANK_TRANSFER">تحويل بنكي</option>
                    <option value="WALLET_TRANSFER">محفظة إلكترونية</option>
                  </Select>
                  <Button
                    disabled={!(transfer[settlement.id]?.reference ?? "").trim() || action.isPending}
                    onClick={() =>
                      action.mutate({
                        path: `/finance/settlements/${settlement.id}/complete`,
                        body: {
                          transferReference: transfer[settlement.id]?.reference,
                          transferMethod: transfer[settlement.id]?.method ?? "BANK_TRANSFER",
                        },
                      })
                    }
                  >
                    تسجيل التحويل وإغلاق التسوية
                  </Button>
                </div>
              ) : null}
            </div>
          ))
        ) : (
          <Empty label="لا توجد تسويات في هذه الحالة" />
        )}
      </Card>
    </div>
  );
}

export default function AdminFinancePage() {
  return (
    <RequireAuth roles={["FINANCIAL_ADMIN"]}>
      <FinanceView />
    </RequireAuth>
  );
}
