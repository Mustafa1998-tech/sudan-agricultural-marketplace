"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import type { User } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Field, Input } from "@/components/ui/Input";
import { ErrorBox, Loading, SuccessBox } from "@/components/States";

interface Address {
  id: string;
  label?: string | null;
  city: string;
  addressLine: string;
  phone?: string | null;
  isDefault: boolean;
}

function ProfileView() {
  const { user, refresh } = useAuth();
  const queryClient = useQueryClient();
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [fullName, setFullName] = useState(user?.fullName ?? "");
  const [phone, setPhone] = useState(user?.phone ?? "");
  const [businessName, setBusinessName] = useState(user?.businessName ?? "");
  const [address, setAddress] = useState({ label: "", city: "", addressLine: "", phone: "" });

  const addresses = useQuery({ queryKey: ["addresses"], queryFn: () => api<Address[]>("/users/me/addresses") });
  const saveProfile = useMutation({
    mutationFn: () => api<User>("/users/me", { method: "PUT", body: JSON.stringify({ fullName, phone, businessName }) }),
    onSuccess: async () => {
      await refresh();
      setErrorMessage(null);
      setMessage("تم حفظ الملف الشخصي");
    },
    onError: (error: Error) => setErrorMessage(error.message),
  });
  const addAddress = useMutation({
    mutationFn: () =>
      api<Address>("/users/me/addresses", {
        method: "POST",
        body: JSON.stringify({ ...address, isDefault: false }),
      }),
    onSuccess: () => {
      setAddress({ label: "", city: "", addressLine: "", phone: "" });
      queryClient.invalidateQueries({ queryKey: ["addresses"] });
    },
    onError: (error: Error) => setErrorMessage(error.message),
  });
  const deleteAddress = useMutation({
    mutationFn: (id: string) => api(`/users/me/addresses/${id}`, { method: "DELETE" }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ["addresses"] }),
    onError: (error: Error) => setErrorMessage(error.message),
  });

  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">الملف الشخصي</h1>
      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      <Card className="flex flex-col gap-3">
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <Field label="الاسم الكامل">
            <Input value={fullName} onChange={(event) => setFullName(event.target.value)} />
          </Field>
          <Field label="رقم الهاتف">
            <Input value={phone ?? ""} onChange={(event) => setPhone(event.target.value)} />
          </Field>
          <Field label="اسم المنشأة (اختياري)">
            <Input value={businessName ?? ""} onChange={(event) => setBusinessName(event.target.value)} />
          </Field>
          <Field label="البريد الإلكتروني">
            <Input value={user?.email ?? ""} disabled />
          </Field>
        </div>
        <Button className="w-fit" onClick={() => saveProfile.mutate()} disabled={saveProfile.isPending}>
          حفظ
        </Button>
      </Card>

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">العناوين</h2>
        {addresses.isLoading ? (
          <Loading />
        ) : (
          <ul className="flex flex-col gap-2 text-sm">
            {(addresses.data ?? []).map((item) => (
              <li key={item.id} className="flex items-center justify-between gap-2 rounded-md bg-stone-50 px-3 py-2">
                <span>
                  {item.label ? `${item.label} — ` : ""}
                  {item.city}: {item.addressLine}
                  {item.isDefault ? " (افتراضي)" : ""}
                </span>
                <Button variant="ghost" onClick={() => deleteAddress.mutate(item.id)}>
                  حذف
                </Button>
              </li>
            ))}
            {(addresses.data ?? []).length === 0 ? <li className="text-stone-500">لا توجد عناوين محفوظة.</li> : null}
          </ul>
        )}
        <div className="grid grid-cols-1 gap-2 sm:grid-cols-4">
          <Input placeholder="تسمية (منزل/مزرعة)" value={address.label}
            onChange={(event) => setAddress({ ...address, label: event.target.value })} />
          <Input placeholder="المدينة" value={address.city}
            onChange={(event) => setAddress({ ...address, city: event.target.value })} />
          <Input placeholder="العنوان بالتفصيل" value={address.addressLine}
            onChange={(event) => setAddress({ ...address, addressLine: event.target.value })} />
          <Input placeholder="هاتف" value={address.phone}
            onChange={(event) => setAddress({ ...address, phone: event.target.value })} />
        </div>
        <Button
          variant="outline"
          className="w-fit"
          onClick={() => addAddress.mutate()}
          disabled={!address.city.trim() || !address.addressLine.trim() || addAddress.isPending}
        >
          إضافة عنوان
        </Button>
      </Card>
    </div>
  );
}

export default function ProfilePage() {
  return (
    <RequireAuth roles={["BUYER", "SELLER"]}>
      <ProfileView />
    </RequireAuth>
  );
}
