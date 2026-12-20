"use client";

import { useState } from "react";
import { useParams } from "next/navigation";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { formatDate, formatMoney } from "@/lib/format";
import { ORDER_STATUS, PAYMENT_STATUS } from "@/lib/status";
import type { ParentOrder } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Field, Input, Select, Textarea } from "@/components/ui/Input";
import { ErrorBox, Loading, SuccessBox } from "@/components/States";

const CANCELLABLE = new Set(["PENDING", "ACCEPTED", "AWAITING_PAYMENT"]);
const DISPUTABLE = new Set(["PENDING", "ACCEPTED", "AWAITING_PAYMENT", "PAID", "PREPARING", "READY_FOR_DELIVERY", "IN_DELIVERY", "COMPLETED"]);

function OrderDetail() {
  const params = useParams<{ id: string }>();
  const id = params.id;
  const queryClient = useQueryClient();
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);
  const [reference, setReference] = useState("");
  const [method, setMethod] = useState("BANK_TRANSFER");
  const [file, setFile] = useState<File | null>(null);
  const [disputeFor, setDisputeFor] = useState<string | null>(null);
  const [disputeReason, setDisputeReason] = useState("");
  const [reviewProduct, setReviewProduct] = useState("");
  const [reviewRating, setReviewRating] = useState(5);
  const [reviewComment, setReviewComment] = useState("");

  const order = useQuery({ queryKey: ["order", id], queryFn: () => api<ParentOrder>(`/orders/${id}`) });

  const invalidate = () => {
    queryClient.invalidateQueries({ queryKey: ["order", id] });
    queryClient.invalidateQueries({ queryKey: ["orders"] });
  };
  const onSuccess = (text: string) => {
    setErrorMessage(null);
    setMessage(text);
    invalidate();
  };
  const onError = (error: Error) => {
    setMessage(null);
    setErrorMessage(error.message);
  };

  const cancel = useMutation({
    mutationFn: () => api(`/orders/${id}/cancel`, { method: "POST" }),
    onSuccess: () => onSuccess("تم إلغاء الطلب"),
    onError,
  });
  const confirmReceipt = useMutation({
    mutationFn: (sellerOrderId: string) => api(`/seller-orders/${sellerOrderId}/confirm-receipt`, { method: "POST" }),
    onSuccess: () => onSuccess("تم تأكيد الاستلام"),
    onError,
  });
  const dispute = useMutation({
    mutationFn: ({ sellerOrderId, reason }: { sellerOrderId: string; reason: string }) =>
      api(`/seller-orders/${sellerOrderId}/dispute`, { method: "POST", body: JSON.stringify({ reason }) }),
    onSuccess: () => {
      setDisputeFor(null);
      setDisputeReason("");
      onSuccess("تم فتح النزاع");
    },
    onError,
  });
  const submitReceipt = useMutation({
    mutationFn: () => {
      const formData = new FormData();
      if (file) formData.append("file", file);
      formData.append("reference", reference);
      formData.append("method", method);
      return api(`/orders/${id}/receipt`, { method: "POST", body: formData });
    },
    onSuccess: () => {
      setFile(null);
      setReference("");
      onSuccess("تم رفع الإيصال، بانتظار المراجعة المالية");
    },
    onError,
  });
  const submitReview = useMutation({
    mutationFn: () =>
      api("/reviews", {
        method: "POST",
        body: JSON.stringify({ productId: reviewProduct, rating: reviewRating, comment: reviewComment }),
      }),
    onSuccess: () => {
      setReviewComment("");
      onSuccess("تم إرسال التقييم");
    },
    onError,
  });

  if (order.isLoading) return <Loading />;
  if (order.error) return <ErrorBox message={(order.error as Error).message} />;
  const data = order.data;
  if (!data) return null;

  const latestPayment = data.payments.length > 0 ? data.payments[data.payments.length - 1] : null;
  const receiptAllowed = !["PAID", "COMPLETED", "CANCELLED", "REFUNDED"].includes(data.status)
    && (!latestPayment || !["VERIFIED", "PENDING_VERIFICATION", "REFUNDED"].includes(latestPayment.status));
  const completedProducts = data.sellerOrders
    .filter((so) => so.status === "COMPLETED")
    .flatMap((so) => so.items);

  return (
    <div className="flex flex-col gap-5">
      <Card>
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h1 className="text-lg font-bold text-stone-800">طلب {data.id.slice(0, 8)}</h1>
            <p className="text-xs text-stone-500">{formatDate(data.createdAt)}</p>
          </div>
          <div className="flex items-center gap-3">
            <StatusBadge status={data.status} labels={ORDER_STATUS} />
            <span className="font-bold text-emerald-800">{formatMoney(data.totalMinor)}</span>
          </div>
        </div>
        <div className="mt-3 grid grid-cols-1 gap-1 text-sm text-stone-600 sm:grid-cols-2">
          <p>المستلم: {data.buyerName}</p>
          <p>الهاتف: {data.buyerPhone || "—"}</p>
          <p>مدينة التسليم: {data.deliveryCity}</p>
          <p>العنوان: {data.deliveryAddress}</p>
        </div>
        {data.notes ? <p className="mt-2 text-sm text-stone-500">ملاحظات: {data.notes}</p> : null}
        {CANCELLABLE.has(data.status) ? (
          <Button variant="danger" className="mt-3" onClick={() => cancel.mutate()} disabled={cancel.isPending}>
            إلغاء الطلب
          </Button>
        ) : null}
      </Card>

      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      <h2 className="font-semibold text-stone-800">طلبات البائعين</h2>
      {data.sellerOrders.map((so) => (
        <Card key={so.id} className="flex flex-col gap-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <span className="font-medium text-stone-800">{so.storeName}</span>
            <StatusBadge status={so.status} labels={ORDER_STATUS} />
          </div>
          <ul className="flex flex-col gap-1 text-sm text-stone-600">
            {so.items.map((item) => (
              <li key={item.id} className="flex justify-between gap-2">
                <span>
                  {item.productName} × {item.quantity} {item.unit}
                </span>
                <span>{formatMoney(item.lineTotalMinor)}</span>
              </li>
            ))}
          </ul>
          {so.rejectionReason ? <p className="text-sm text-red-700">سبب الرفض: {so.rejectionReason}</p> : null}
          {so.disputeReason ? <p className="text-sm text-amber-700">سبب النزاع: {so.disputeReason}</p> : null}
          <div className="flex flex-wrap gap-2">
            {so.status === "IN_DELIVERY" ? (
              <Button onClick={() => confirmReceipt.mutate(so.id)} disabled={confirmReceipt.isPending}>
                تأكيد الاستلام
              </Button>
            ) : null}
            {DISPUTABLE.has(so.status) ? (
              <Button variant="outline" onClick={() => setDisputeFor(disputeFor === so.id ? null : so.id)}>
                فتح نزاع
              </Button>
            ) : null}
          </div>
          {disputeFor === so.id ? (
            <div className="flex flex-col gap-2 rounded-md bg-stone-50 p-3">
              <Field label="سبب النزاع">
                <Textarea value={disputeReason} onChange={(event) => setDisputeReason(event.target.value)} />
              </Field>
              <Button
                variant="danger"
                className="w-fit"
                disabled={!disputeReason.trim() || dispute.isPending}
                onClick={() => dispute.mutate({ sellerOrderId: so.id, reason: disputeReason })}
              >
                إرسال النزاع
              </Button>
            </div>
          ) : null}
        </Card>
      ))}

      <Card>
        <h2 className="mb-2 font-semibold text-stone-800">الدفع</h2>
        {data.payments.length > 0 ? (
          <ul className="mb-3 flex flex-col gap-2 text-sm">
            {data.payments.map((payment) => (
              <li key={payment.id} className="flex flex-wrap items-center gap-2 rounded-md bg-stone-50 px-2 py-1">
                <span>محاولة {payment.attemptNo}</span>
                <StatusBadge status={payment.status} labels={PAYMENT_STATUS} />
                <span>{formatMoney(payment.amountMinor)}</span>
                {payment.externalReference ? <span className="text-stone-500">مرجع: {payment.externalReference}</span> : null}
                {payment.rejectionReason ? <span className="text-red-700">سبب الرفض: {payment.rejectionReason}</span> : null}
              </li>
            ))}
          </ul>
        ) : (
          <p className="mb-3 text-sm text-stone-500">لم يتم رفع إيصال بعد.</p>
        )}
        {receiptAllowed ? (
          <div className="flex flex-col gap-2">
            <Field label="إيصال التحويل (صورة أو PDF)">
              <Input type="file" accept="image/png,image/jpeg,image/webp,application/pdf"
                onChange={(event) => setFile(event.target.files?.[0] ?? null)} />
            </Field>
            <Field label="مرجع العملية البنكية">
              <Input value={reference} onChange={(event) => setReference(event.target.value)} placeholder="رقم الحوالة…" />
            </Field>
            <Field label="طريقة الدفع">
              <Select value={method} onChange={(event) => setMethod(event.target.value)}>
                <option value="BANK_TRANSFER">تحويل بنكي</option>
                <option value="WALLET_TRANSFER">محفظة إلكترونية</option>
              </Select>
            </Field>
            <Button onClick={() => submitReceipt.mutate()} disabled={!file || submitReceipt.isPending} className="w-fit">
              رفع الإيصال
            </Button>
            <p className="text-xs text-stone-500">رفع الإيصال لا يعني تأكيد الدفع — يعتمده المسؤول المالي بعد المراجعة.</p>
          </div>
        ) : null}
      </Card>

      {completedProducts.length > 0 ? (
        <Card>
          <h2 className="mb-2 font-semibold text-stone-800">تقييم المنتجات المستلمة</h2>
          <div className="flex flex-col gap-2 sm:flex-row">
            <Select value={reviewProduct} onChange={(event) => setReviewProduct(event.target.value)} className="sm:w-64">
              <option value="">اختر منتجاً…</option>
              {Array.from(new Map(completedProducts.map((item) => [item.productId, item.productName])).entries()).map(
                ([productId, name]) => (
                  <option key={productId} value={productId}>
                    {name}
                  </option>
                )
              )}
            </Select>
            <Select value={reviewRating} onChange={(event) => setReviewRating(Number(event.target.value))} className="sm:w-32">
              {[5, 4, 3, 2, 1].map((rating) => (
                <option key={rating} value={rating}>
                  {rating} نجوم
                </option>
              ))}
            </Select>
            <Input
              placeholder="تعليق (اختياري)"
              value={reviewComment}
              onChange={(event) => setReviewComment(event.target.value)}
              className="flex-1"
            />
            <Button
              onClick={() => submitReview.mutate()}
              disabled={!reviewProduct || submitReview.isPending}
            >
              إرسال
            </Button>
          </div>
        </Card>
      ) : null}
    </div>
  );
}

export default function OrderDetailPage() {
  return (
    <RequireAuth roles={["BUYER"]}>
      <OrderDetail />
    </RequireAuth>
  );
}
