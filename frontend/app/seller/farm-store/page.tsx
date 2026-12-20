"use client";

import { useEffect, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import type { Farm, Store } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Field, Input, Textarea } from "@/components/ui/Input";
import { ErrorBox, Loading, SuccessBox } from "@/components/States";

function FarmStoreView() {
  const queryClient = useQueryClient();
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [farm, setFarm] = useState({ name: "", city: "دنقلا", latitude: 19.17, longitude: 30.48, sizeNote: "", description: "" });
  const [store, setStore] = useState({ name: "", description: "", city: "دنقلا", latitude: 19.17, longitude: 30.48, logoUrl: "" });

  const farms = useQuery({ queryKey: ["seller-farms"], queryFn: () => api<Farm[]>("/seller/farms") });
  const storeQuery = useQuery({ queryKey: ["seller-store"], queryFn: () => api<Store>("/seller/store"), retry: false });

  useEffect(() => {
    if (storeQuery.data) {
      setStore({
        name: storeQuery.data.name,
        description: storeQuery.data.description ?? "",
        city: storeQuery.data.city ?? "دنقلا",
        latitude: storeQuery.data.latitude ?? 19.17,
        longitude: storeQuery.data.longitude ?? 30.48,
        logoUrl: storeQuery.data.logoUrl ?? "",
      });
    }
  }, [storeQuery.data]);

  const addFarm = useMutation({
    mutationFn: () => api<Farm>("/seller/farms", { method: "POST", body: JSON.stringify(farm) }),
    onSuccess: () => {
      setFarm({ name: "", city: "دنقلا", latitude: 19.17, longitude: 30.48, sizeNote: "", description: "" });
      setMessage("تمت إضافة المزرعة");
      setErrorMessage(null);
      queryClient.invalidateQueries({ queryKey: ["seller-farms"] });
    },
    onError: (error: Error) => setErrorMessage(error.message),
  });
  const saveStore = useMutation({
    mutationFn: () =>
      api<Store>(storeQuery.data ? "/seller/store" : "/seller/stores", {
        method: storeQuery.data ? "PUT" : "POST",
        body: JSON.stringify(store),
      }),
    onSuccess: () => {
      setMessage("تم حفظ المتجر");
      setErrorMessage(null);
      queryClient.invalidateQueries({ queryKey: ["seller-store"] });
    },
    onError: (error: Error) => setErrorMessage(error.message),
  });

  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">المزارع والمتجر</h1>
      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">مزارعي</h2>
        {farms.isLoading ? (
          <Loading />
        ) : (
          <ul className="flex flex-col gap-2 text-sm">
            {(farms.data ?? []).map((item) => (
              <li key={item.id} className="rounded-md bg-stone-50 px-3 py-2">
                <strong>{item.name}</strong> — {item.city ?? ""}
                {item.latitude && item.longitude ? ` (${item.latitude}, ${item.longitude})` : ""}
                {item.sizeNote ? ` · ${item.sizeNote}` : ""}
              </li>
            ))}
            {(farms.data ?? []).length === 0 ? <li className="text-stone-500">لا توجد مزارع مسجلة.</li> : null}
          </ul>
        )}
        <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
          <Field label="اسم المزرعة">
            <Input value={farm.name} onChange={(event) => setFarm({ ...farm, name: event.target.value })} />
          </Field>
          <Field label="المدينة">
            <Input value={farm.city} onChange={(event) => setFarm({ ...farm, city: event.target.value })} />
          </Field>
          <Field label="خط العرض">
            <Input type="number" step="0.0001" value={farm.latitude}
              onChange={(event) => setFarm({ ...farm, latitude: Number(event.target.value) })} />
          </Field>
          <Field label="خط الطول">
            <Input type="number" step="0.0001" value={farm.longitude}
              onChange={(event) => setFarm({ ...farm, longitude: Number(event.target.value) })} />
          </Field>
          <Field label="المساحة (اختياري)">
            <Input value={farm.sizeNote} onChange={(event) => setFarm({ ...farm, sizeNote: event.target.value })} />
          </Field>
          <Field label="وصف (اختياري)">
            <Input value={farm.description} onChange={(event) => setFarm({ ...farm, description: event.target.value })} />
          </Field>
        </div>
        <Button className="w-fit" onClick={() => addFarm.mutate()} disabled={!farm.name.trim() || addFarm.isPending}>
          إضافة مزرعة
        </Button>
      </Card>

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">المتجر</h2>
        <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
          <Field label="اسم المتجر">
            <Input value={store.name} onChange={(event) => setStore({ ...store, name: event.target.value })} />
          </Field>
          <Field label="المدينة">
            <Input value={store.city} onChange={(event) => setStore({ ...store, city: event.target.value })} />
          </Field>
          <Field label="خط العرض">
            <Input type="number" step="0.0001" value={store.latitude}
              onChange={(event) => setStore({ ...store, latitude: Number(event.target.value) })} />
          </Field>
          <Field label="خط الطول">
            <Input type="number" step="0.0001" value={store.longitude}
              onChange={(event) => setStore({ ...store, longitude: Number(event.target.value) })} />
          </Field>
          <div className="sm:col-span-2">
            <Field label="وصف المتجر">
              <Textarea value={store.description} onChange={(event) => setStore({ ...store, description: event.target.value })} />
            </Field>
          </div>
        </div>
        <Button className="w-fit" onClick={() => saveStore.mutate()} disabled={!store.name.trim() || saveStore.isPending}>
          {storeQuery.data ? "حفظ التعديلات" : "إنشاء المتجر"}
        </Button>
      </Card>
    </div>
  );
}

export default function FarmStorePage() {
  return (
    <RequireAuth roles={["SELLER"]}>
      <FarmStoreView />
    </RequireAuth>
  );
}
