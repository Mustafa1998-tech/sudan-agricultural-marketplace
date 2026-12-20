"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { SELLER_STATUS } from "@/lib/status";
import type { SellerProfile } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Field, Input, Textarea } from "@/components/ui/Input";
import { ErrorBox, SuccessBox } from "@/components/States";

function OnboardingView() {
  const router = useRouter();
  const queryClient = useQueryClient();
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [form, setForm] = useState({ businessName: "", description: "", city: "دنقلا", contactPhone: "", documentsNote: "" });

  const profile = useQuery({
    queryKey: ["seller-profile"],
    queryFn: () => api<SellerProfile>("/seller/profile"),
    retry: false,
  });

  useEffect(() => {
    if (profile.data) {
      setForm({
        businessName: profile.data.businessName ?? "",
        description: profile.data.description ?? "",
        city: profile.data.city ?? "دنقلا",
        contactPhone: profile.data.contactPhone ?? "",
        documentsNote: profile.data.documentsNote ?? "",
      });
    }
  }, [profile.data]);

  const save = useMutation({
    mutationFn: () => api<SellerProfile>("/seller/onboarding", { method: "POST", body: JSON.stringify(form) }),
    onSuccess: () => {
      setErrorMessage(null);
      setMessage("تم إرسال البيانات للمراجعة");
      queryClient.invalidateQueries({ queryKey: ["seller-profile"] });
      router.push("/seller");
    },
    onError: (error: Error) => setErrorMessage(error.message),
  });

  return (
    <div className="mx-auto max-w-2xl">
      <Card className="flex flex-col gap-3">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h1 className="text-lg font-bold text-stone-800">بيانات البائع</h1>
          {profile.data ? <StatusBadge status={profile.data.status} labels={SELLER_STATUS} /> : null}
        </div>
        {profile.data?.rejectionReason ? (
          <p className="rounded-md bg-red-50 px-3 py-2 text-sm text-red-700">
            سبب الرفض السابق: {profile.data.rejectionReason}
          </p>
        ) : null}
        {message ? <SuccessBox message={message} /> : null}
        {errorMessage ? <ErrorBox message={errorMessage} /> : null}
        <Field label="اسم النشاط التجاري / المزرعة">
          <Input value={form.businessName} onChange={(event) => setForm({ ...form, businessName: event.target.value })} />
        </Field>
        <Field label="وصف النشاط">
          <Textarea value={form.description} onChange={(event) => setForm({ ...form, description: event.target.value })} />
        </Field>
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <Field label="المدينة">
            <Input value={form.city} onChange={(event) => setForm({ ...form, city: event.target.value })} />
          </Field>
          <Field label="هاتف التواصل">
            <Input value={form.contactPhone} onChange={(event) => setForm({ ...form, contactPhone: event.target.value })} />
          </Field>
        </div>
        <Field label="ملاحظات المستندات (تُطلب عند الحاجة حسب السياسة)">
          <Textarea value={form.documentsNote} onChange={(event) => setForm({ ...form, documentsNote: event.target.value })} />
        </Field>
        <Button className="w-fit" onClick={() => save.mutate()} disabled={save.isPending || !form.businessName.trim()}>
          {save.isPending ? "جارٍ الإرسال…" : "إرسال للمراجعة"}
        </Button>
        <p className="text-xs leading-5 text-stone-500">
          بعد الاعتماد من فريق العمليات يمكنك إنشاء المتجر والمنتجات. لا تُفترض متطلبات قانونية غير موثقة.
        </p>
      </Card>
    </div>
  );
}

export default function SellerOnboardingPage() {
  return (
    <RequireAuth roles={["SELLER"]}>
      <OnboardingView />
    </RequireAuth>
  );
}
