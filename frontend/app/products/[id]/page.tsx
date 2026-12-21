"use client";

import { useParams } from "next/navigation";
import Link from "next/link";
import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { formatMoney } from "@/lib/format";
import { UNIT_LABELS } from "@/lib/status";
import type { Cart, Page, Product, Review } from "@/lib/types";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Input } from "@/components/ui/Input";
import { Empty, ErrorBox, Loading, SuccessBox } from "@/components/States";

export default function ProductDetailPage() {
  const params = useParams<{ id: string }>();
  const id = params.id;
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const [quantity, setQuantity] = useState(1);
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  const product = useQuery({
    queryKey: ["product", id],
    queryFn: () => api<Product>(`/public/products/${id}`),
  });
  const reviews = useQuery({
    queryKey: ["product-reviews", id],
    queryFn: () => api<Page<Review>>(`/public/products/${id}/reviews?size=10`),
  });

  const addToCart = useMutation({
    mutationFn: () =>
      api<Cart>("/cart/items", { method: "POST", body: JSON.stringify({ productId: id, quantity }) }),
    onSuccess: () => {
      setErrorMessage(null);
      setMessage("تمت إضافة المنتج إلى السلة");
      queryClient.invalidateQueries({ queryKey: ["cart"] });
    },
    onError: (error: Error) => setErrorMessage(error.message),
  });

  if (product.isLoading) return <Loading />;
  if (product.error) return <ErrorBox message={(product.error as Error).message} />;
  if (!product.data) return <Empty />;
  const item = product.data;

  return (
    <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
      <div className="lg:col-span-2 flex flex-col gap-4">
        <Card>
          <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
            <div>
              <h1 className="text-xl font-bold text-stone-800">{item.name}</h1>
              <p className="mt-1 text-sm text-stone-500">
                {item.categoryName} · {item.storeName}
              </p>
            </div>
            <span className="text-lg font-bold text-emerald-800">
              {formatMoney(item.priceMinor)} / {UNIT_LABELS[item.unit] ?? item.unit}
            </span>
          </div>
          <p className="mt-3 text-sm leading-6 text-stone-700">{item.description || "لا يوجد وصف للمنتج."}</p>
          <p className="mt-3 text-sm text-stone-500">
            الكمية المتاحة: <strong>{item.availableQty}</strong> {UNIT_LABELS[item.unit] ?? item.unit}
          </p>

          <div className="mt-4 flex flex-wrap items-end gap-2">
            <label className="flex flex-col gap-1 text-sm">
              <span className="font-medium text-stone-700">الكمية</span>
              <Input
                type="number"
                min={1}
                max={Math.max(1, item.availableQty)}
                value={quantity}
                onChange={(event) => {
                  const requested = Number(event.target.value);
                  const clamped = Math.min(Math.max(1, requested || 1), Math.max(1, item.availableQty));
                  setQuantity(clamped);
                }}
                className="w-28"
              />
              <span className="text-xs text-stone-500">الحد الأقصى المتاح: {item.availableQty}</span>
            </label>
            {user?.role === "BUYER" ? (
              <Button
                onClick={() => addToCart.mutate()}
                disabled={addToCart.isPending || item.availableQty <= 0 || quantity > item.availableQty}
              >
                {addToCart.isPending ? "جارٍ الإضافة…" : "أضف إلى السلة"}
              </Button>
            ) : (
              <Link href={`/login?next=/products/${id}`} className="text-sm text-emerald-700 hover:underline">
                سجّل الدخول كمشتري للشراء
              </Link>
            )}
          </div>
          {message ? <div className="mt-3"><SuccessBox message={message} /></div> : null}
          {errorMessage ? <div className="mt-3"><ErrorBox message={errorMessage} /></div> : null}
        </Card>

        <Card>
          <h2 className="mb-3 font-semibold text-stone-800">التقييمات</h2>
          {reviews.isLoading ? (
            <Loading />
          ) : reviews.data && reviews.data.content.length > 0 ? (
            <ul className="flex flex-col gap-3">
              {reviews.data.content.map((review) => (
                <li key={review.id} className="border-b border-stone-100 pb-3 last:border-0">
                  <div className="flex items-center gap-2 text-sm">
                    <span className="font-medium text-stone-700">{review.buyerName}</span>
                    <span className="text-amber-600">{"★".repeat(review.rating)}{"☆".repeat(5 - review.rating)}</span>
                  </div>
                  {review.comment ? <p className="mt-1 text-sm text-stone-600">{review.comment}</p> : null}
                </li>
              ))}
            </ul>
          ) : (
            <Empty label="لا توجد تقييمات بعد" />
          )}
        </Card>
      </div>

      <Card className="h-fit">
        <h2 className="font-semibold text-stone-800">البائع</h2>
        <p className="mt-1 text-sm text-stone-600">{item.storeName}</p>
        <Link href={`/stores/${item.storeId}`} className="mt-3 inline-block text-sm text-emerald-700 hover:underline">
          زيارة المتجر
        </Link>
        <hr className="my-4 border-stone-100" />
        <p className="text-xs leading-5 text-stone-500">
          الدفع بتحويل بنكي أو محفظة إلكترونية مع رفع إيصال ومراجعة مالية بشرية. لا تُحفظ بيانات بطاقات.
        </p>
      </Card>
    </div>
  );
}
