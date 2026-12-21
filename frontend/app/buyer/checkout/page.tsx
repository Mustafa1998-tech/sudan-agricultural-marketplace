"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { api } from "@/lib/api";
import { formatMoney } from "@/lib/format";
import type { Cart, ParentOrder } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Field, Input, Select, Textarea } from "@/components/ui/Input";
import { Empty, ErrorBox, Loading } from "@/components/States";

const schema = z.object({
  buyerName: z.string().min(2, "الاسم مطلوب"),
  buyerPhone: z.string().optional(),
  deliveryCity: z.string().min(1, "المدينة مطلوبة"),
  deliveryAddress: z.string().min(3, "العنوان مطلوب"),
  notes: z.string().optional(),
  paymentMethod: z.enum(["BANK_TRANSFER", "WALLET_TRANSFER"]),
});

type FormValues = z.infer<typeof schema>;

interface SavedAddress {
  id: string;
  label?: string | null;
  city: string;
  addressLine: string;
  phone?: string | null;
  isDefault: boolean;
}

function CheckoutForm() {
  const router = useRouter();
  const queryClient = useQueryClient();
  const [serverError, setServerError] = useState<string | null>(null);
  const cart = useQuery({ queryKey: ["cart"], queryFn: () => api<Cart>("/cart") });
  const {
    register,
    handleSubmit,
    setValue,
    formState: { errors, isSubmitting },
  } = useForm<FormValues>({
    resolver: zodResolver(schema),
    defaultValues: { paymentMethod: "BANK_TRANSFER" },
  });
  const addresses = useQuery({
    queryKey: ["addresses"],
    queryFn: () => api<SavedAddress[]>("/users/me/addresses"),
  });

  const onSubmit = async (values: FormValues) => {
    setServerError(null);
    try {
      const order = await api<ParentOrder>("/orders/checkout", {
        method: "POST",
        headers: { "Idempotency-Key": crypto.randomUUID() },
        body: JSON.stringify(values),
      });
      queryClient.invalidateQueries({ queryKey: ["cart"] });
      queryClient.invalidateQueries({ queryKey: ["orders"] });
      router.push(`/buyer/orders/${order.id}`);
    } catch (error) {
      setServerError((error as Error).message);
    }
  };

  if (cart.isLoading) return <Loading />;
  if (cart.error) return <ErrorBox message={(cart.error as Error).message} />;
  if (!cart.data || cart.data.items.length === 0) return <Empty label="السلة فارغة — أضف منتجات أولاً" />;

  return (
    <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
      <Card className="lg:col-span-2">
        <h1 className="mb-4 text-lg font-bold text-stone-800">إتمام الشراء</h1>
        {serverError ? <div className="mb-3"><ErrorBox message={serverError} /></div> : null}
        <form className="grid grid-cols-1 gap-3 sm:grid-cols-2" onSubmit={handleSubmit(onSubmit)}>
          <Field label="اسم المستلم">
            <Input {...register("buyerName")} />
            {errors.buyerName ? <span className="text-xs text-red-600">{errors.buyerName.message}</span> : null}
          </Field>
          <Field label="رقم الهاتف">
            <Input {...register("buyerPhone")} />
          </Field>
          <Field label="مدينة التسليم">
            <Input {...register("deliveryCity")} placeholder="دنقلا" />
            {errors.deliveryCity ? <span className="text-xs text-red-600">{errors.deliveryCity.message}</span> : null}
          </Field>
          <Field label="طريقة الدفع">
            <Select {...register("paymentMethod")}>
              <option value="BANK_TRANSFER">تحويل بنكي</option>
              <option value="WALLET_TRANSFER">محفظة إلكترونية</option>
            </Select>
          </Field>
          <div className="sm:col-span-2">
            <Field label="عنوان التسليم بالتفصيل">
              <Textarea {...register("deliveryAddress")} rows={2} />
              {errors.deliveryAddress ? <span className="text-xs text-red-600">{errors.deliveryAddress.message}</span> : null}
            </Field>
          </div>
          {addresses.data && addresses.data.length > 0 ? (
            <div className="sm:col-span-2">
              <p className="mb-1 text-sm font-medium text-stone-700">أو استخدم عنواناً محفوظاً:</p>
              <div className="flex flex-wrap gap-2">
                {addresses.data.map((address) => (
                  <button
                    type="button"
                    key={address.id}
                    onClick={() => {
                      setValue("deliveryCity", address.city);
                      setValue("deliveryAddress", address.addressLine);
                      if (address.phone) setValue("buyerPhone", address.phone);
                    }}
                    className="rounded-full border border-stone-300 bg-white px-3 py-1 text-xs text-stone-700 transition hover:border-emerald-400 hover:text-emerald-800"
                  >
                    {address.label ? `${address.label} — ` : ""}
                    {address.city}
                  </button>
                ))}
              </div>
            </div>
          ) : null}
          <div className="sm:col-span-2">
            <Field label="ملاحظات (اختياري)">
              <Textarea {...register("notes")} rows={2} />
            </Field>
          </div>
          <div className="sm:col-span-2">
            <Button type="submit" disabled={isSubmitting} className="w-full">
              {isSubmitting ? "جارٍ إنشاء الطلب…" : "تأكيد الطلب"}
            </Button>
          </div>
        </form>
      </Card>
      <Card className="h-fit">
        <h2 className="mb-2 font-semibold text-stone-800">ملخص السلة</h2>
        <ul className="flex flex-col gap-1 text-sm text-stone-600">
          {cart.data.items.map((item) => (
            <li key={item.id} className="flex justify-between gap-2">
              <span>
                {item.name} × {item.quantity}
              </span>
              <span>{formatMoney(item.lineTotalMinor)}</span>
            </li>
          ))}
        </ul>
        <hr className="my-2 border-stone-100" />
        <p className="flex justify-between font-semibold">
          <span>الإجمالي</span>
          <span className="text-emerald-800">{formatMoney(cart.data.totalMinor)}</span>
        </p>
        <p className="mt-3 text-xs leading-5 text-stone-500">
          بعد إنشاء الطلب ستحصل على رقم طلب لرفع إيصال الدفع. اعتماد الدفع يتم من المسؤول المالي بعد المراجعة.
        </p>
      </Card>
    </div>
  );
}

export default function CheckoutPage() {
  return (
    <RequireAuth roles={["BUYER"]}>
      <CheckoutForm />
    </RequireAuth>
  );
}
