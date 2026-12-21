"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { formatMoney } from "@/lib/format";
import { PRODUCT_STATUS, UNIT_LABELS } from "@/lib/status";
import type { Category, Page, Product } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Field, Input, Select, Textarea } from "@/components/ui/Input";
import { Empty, ErrorBox, Loading, SuccessBox } from "@/components/States";

const UNITS = ["KG", "TON", "PIECE", "SACK", "BUNDLE", "LITER"];

function ProductsView() {
  const queryClient = useQueryClient();
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [form, setForm] = useState({
    name: "",
    description: "",
    categoryId: "",
    unit: "KG",
    priceSdg: "",
    initialStock: "0",
    imageUrl: "",
  });
  const [adjustFor, setAdjustFor] = useState<string | null>(null);
  const [adjust, setAdjust] = useState({ delta: "", reason: "" });
  const [editFor, setEditFor] = useState<string | null>(null);
  const [editForm, setEditForm] = useState({ name: "", priceSdg: "" });

  const products = useQuery({
    queryKey: ["seller-products"],
    queryFn: () => api<Page<Product>>("/seller/products?size=50"),
  });
  const categories = useQuery({ queryKey: ["categories"], queryFn: () => api<Category[]>("/public/categories") });

  const refresh = () => queryClient.invalidateQueries({ queryKey: ["seller-products"] });
  const success = (text: string) => {
    setMessage(text);
    setErrorMessage(null);
    refresh();
  };
  const failure = (error: Error) => {
    setMessage(null);
    setErrorMessage(error.message);
  };

  const create = useMutation({
    mutationFn: () =>
      api<Product>("/seller/products", {
        method: "POST",
        body: JSON.stringify({
          name: form.name,
          description: form.description,
          categoryId: form.categoryId,
          unit: form.unit,
          priceMinor: Math.round(Number(form.priceSdg) * 100),
          initialStock: Number(form.initialStock),
          imageUrl: form.imageUrl || null,
        }),
      }),
    onSuccess: () => {
      setForm({ name: "", description: "", categoryId: "", unit: "KG", priceSdg: "", initialStock: "0", imageUrl: "" });
      success("تم إنشاء المنتج كمسودة");
    },
    onError: failure,
  });
  const submit = useMutation({
    mutationFn: (id: string) => api<Product>(`/seller/products/${id}/submit`, { method: "POST" }),
    onSuccess: () => success("تم إرسال المنتج للمراجعة"),
    onError: failure,
  });
  const hide = useMutation({
    mutationFn: (id: string) => api<Product>(`/seller/products/${id}/hide`, { method: "POST" }),
    onSuccess: () => success("تم إخفاء المنتج"),
    onError: failure,
  });
  const adjustInventory = useMutation({
    mutationFn: (productId: string) =>
      api<Product>(`/seller/inventory/${productId}/adjust`, {
        method: "POST",
        body: JSON.stringify({ delta: Number(adjust.delta), reason: adjust.reason }),
      }),
    onSuccess: () => {
      setAdjustFor(null);
      setAdjust({ delta: "", reason: "" });
      success("تم تعديل المخزون");
    },
    onError: failure,
  });
  const updateProduct = useMutation({
    mutationFn: (productId: string) =>
      api<Product>(`/seller/products/${productId}`, {
        method: "PUT",
        body: JSON.stringify({
          name: editForm.name,
          priceMinor: Math.round(Number(editForm.priceSdg) * 100),
        }),
      }),
    onSuccess: () => {
      setEditFor(null);
      success("تم حفظ تعديلات المنتج");
    },
    onError: failure,
  });

  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">المنتجات والمخزون</h1>
      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">منتج جديد</h2>
        <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
          <Field label="اسم المنتج">
            <Input value={form.name} onChange={(event) => setForm({ ...form, name: event.target.value })} />
          </Field>
          <Field label="الفئة">
            <Select value={form.categoryId} onChange={(event) => setForm({ ...form, categoryId: event.target.value })}>
              <option value="">اختر…</option>
              {(categories.data ?? []).map((category) => (
                <option key={category.id} value={category.id}>
                  {category.nameAr}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="الوحدة">
            <Select value={form.unit} onChange={(event) => setForm({ ...form, unit: event.target.value })}>
              {UNITS.map((unit) => (
                <option key={unit} value={unit}>
                  {UNIT_LABELS[unit] ?? unit}
                </option>
              ))}
            </Select>
          </Field>
          <Field label="السعر (ج.س)">
            <Input type="number" min="0" value={form.priceSdg} onChange={(event) => setForm({ ...form, priceSdg: event.target.value })} />
          </Field>
          <Field label="الكمية الابتدائية">
            <Input type="number" min="0" value={form.initialStock}
              onChange={(event) => setForm({ ...form, initialStock: event.target.value })} />
          </Field>
          <Field label="رابط صورة (اختياري)">
            <Input value={form.imageUrl} onChange={(event) => setForm({ ...form, imageUrl: event.target.value })} />
          </Field>
          <div className="sm:col-span-2">
            <Field label="وصف">
              <Textarea value={form.description} onChange={(event) => setForm({ ...form, description: event.target.value })} />
            </Field>
          </div>
        </div>
        <Button
          className="w-fit"
          onClick={() => create.mutate()}
          disabled={create.isPending || !form.name.trim() || !form.categoryId || !form.priceSdg}
        >
          إنشاء مسودة
        </Button>
      </Card>

      <h2 className="font-semibold text-stone-800">منتجاتي</h2>
      {products.isLoading ? (
        <Loading />
      ) : products.error ? (
        <ErrorBox message={(products.error as Error).message} />
      ) : products.data?.content.length ? (
        <div className="flex flex-col gap-2">
          {products.data.content.map((product) => (
            <Card key={product.id} className="flex flex-col gap-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="font-medium text-stone-800">{product.name}</p>
                  <p className="text-sm text-stone-500">
                    {formatMoney(product.priceMinor)} / {UNIT_LABELS[product.unit] ?? product.unit} · متاح {product.availableQty}
                  </p>
                </div>
                <StatusBadge status={product.status} labels={PRODUCT_STATUS} />
              </div>
              {product.moderationReason ? <p className="text-sm text-red-700">{product.moderationReason}</p> : null}
              <div className="flex flex-wrap gap-2">
                {(product.status === "DRAFT" || product.status === "REJECTED") && (
                  <Button onClick={() => submit.mutate(product.id)} disabled={submit.isPending}>
                    إرسال للمراجعة
                  </Button>
                )}
                {product.status === "PUBLISHED" && (
                  <Button variant="outline" onClick={() => hide.mutate(product.id)} disabled={hide.isPending}>
                    إخفاء
                  </Button>
                )}
                <Button variant="ghost" onClick={() => setAdjustFor(adjustFor === product.id ? null : product.id)}>
                  تعديل المخزون
                </Button>
                <Button
                  variant="ghost"
                  onClick={() => {
                    setEditFor(editFor === product.id ? null : product.id);
                    setEditForm({ name: product.name, priceSdg: String(product.priceMinor / 100) });
                  }}
                >
                  تعديل البيانات والسعر
                </Button>
              </div>
              {editFor === product.id ? (
                <div className="flex flex-col gap-2 rounded-md bg-stone-50 p-3 sm:flex-row">
                  <Input placeholder="اسم المنتج" value={editForm.name}
                    onChange={(event) => setEditForm({ ...editForm, name: event.target.value })} className="flex-1" />
                  <Input type="number" min="0" placeholder="السعر (ج.س)" value={editForm.priceSdg}
                    onChange={(event) => setEditForm({ ...editForm, priceSdg: event.target.value })} className="sm:w-36" />
                  <Button onClick={() => updateProduct.mutate(product.id)}
                    disabled={!editForm.name.trim() || !editForm.priceSdg || updateProduct.isPending}>
                    حفظ
                  </Button>
                </div>
              ) : null}
              {adjustFor === product.id ? (
                <div className="flex flex-col gap-2 rounded-md bg-stone-50 p-3 sm:flex-row">
                  <Input type="number" placeholder="الفرق (+/-)" value={adjust.delta}
                    onChange={(event) => setAdjust({ ...adjust, delta: event.target.value })} className="sm:w-32" />
                  <Input placeholder="سبب التعديل (إلزامي)" value={adjust.reason}
                    onChange={(event) => setAdjust({ ...adjust, reason: event.target.value })} className="flex-1" />
                  <Button onClick={() => adjustInventory.mutate(product.id)}
                    disabled={!adjust.delta || !adjust.reason.trim() || adjustInventory.isPending}>
                    تنفيذ
                  </Button>
                </div>
              ) : null}
            </Card>
          ))}
        </div>
      ) : (
        <Empty label="لا توجد منتجات بعد" />
      )}
    </div>
  );
}

export default function SellerProductsPage() {
  return (
    <RequireAuth roles={["SELLER"]}>
      <ProductsView />
    </RequireAuth>
  );
}
