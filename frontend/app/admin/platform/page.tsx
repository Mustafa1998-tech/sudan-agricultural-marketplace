"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { formatDate } from "@/lib/format";
import type { AdminUser, AuditLog, Category, Page } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Field, Input, Select } from "@/components/ui/Input";
import { Empty, ErrorBox, Loading, SuccessBox } from "@/components/States";

const ROLES = ["BUYER", "SELLER", "OPERATIONS_ADMIN", "FINANCIAL_ADMIN", "PLATFORM_ADMIN"];
const ROLE_LABELS: Record<string, string> = {
  BUYER: "مشتري",
  SELLER: "بائع",
  OPERATIONS_ADMIN: "مسؤول عمليات",
  FINANCIAL_ADMIN: "مسؤول مالي",
  PLATFORM_ADMIN: "مدير منصة",
};

function PlatformView() {
  const queryClient = useQueryClient();
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [category, setCategory] = useState({ nameAr: "", nameEn: "", slug: "" });
  const [settingsDraft, setSettingsDraft] = useState<Record<string, string>>({});

  const users = useQuery({ queryKey: ["admin-users"], queryFn: () => api<Page<AdminUser>>("/admin/users?size=50") });
  const categories = useQuery({ queryKey: ["admin-categories"], queryFn: () => api<Category[]>("/admin/categories") });
  const settings = useQuery({ queryKey: ["admin-settings"], queryFn: () => api<Record<string, string>>("/admin/settings") });
  const audit = useQuery({ queryKey: ["admin-audit"], queryFn: () => api<Page<AuditLog>>("/admin/audit-logs?size=30") });

  const success = () => {
    setMessage("تم تنفيذ الإجراء");
    setErrorMessage(null);
    queryClient.invalidateQueries();
  };
  const failure = (error: Error) => {
    setMessage(null);
    setErrorMessage(error.message);
  };

  const updateRole = useMutation({
    mutationFn: ({ id, role }: { id: string; role: string }) =>
      api(`/admin/users/${id}/role`, { method: "PUT", body: JSON.stringify({ role }) }),
    onSuccess: success,
    onError: failure,
  });
  const toggleEnabled = useMutation({
    mutationFn: ({ id, enabled }: { id: string; enabled: boolean }) =>
      api(`/admin/users/${id}/enabled`, { method: "PUT", body: JSON.stringify({ enabled }) }),
    onSuccess: success,
    onError: failure,
  });
  const createCategory = useMutation({
    mutationFn: () =>
      api<Category>("/admin/categories", {
        method: "POST",
        body: JSON.stringify({ nameAr: category.nameAr, nameEn: category.nameEn || null, slug: category.slug || null, active: true }),
      }),
    onSuccess: () => {
      setCategory({ nameAr: "", nameEn: "", slug: "" });
      success();
    },
    onError: failure,
  });
  const deleteCategory = useMutation({
    mutationFn: (id: string) => api(`/admin/categories/${id}`, { method: "DELETE" }),
    onSuccess: success,
    onError: failure,
  });
  const saveSettings = useMutation({
    mutationFn: () =>
      api<Record<string, string>>("/admin/settings", {
        method: "PUT",
        body: JSON.stringify({
          values: Object.fromEntries(
            Object.entries({ ...(settings.data ?? {}), ...settingsDraft }).map(([key, value]) => [key, String(value)])
          ),
        }),
      }),
    onSuccess: () => {
      setSettingsDraft({});
      success();
    },
    onError: failure,
  });

  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">لوحة المنصة</h1>
      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">المستخدمون والأدوار</h2>
        {users.isLoading ? (
          <Loading />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[720px] text-sm">
              <thead className="text-stone-500">
                <tr>
                  <th className="p-1 text-right">الاسم</th>
                  <th className="p-1 text-right">البريد</th>
                  <th className="p-1 text-right">الدور</th>
                  <th className="p-1 text-right">الحالة</th>
                  <th className="p-1 text-right">إجراء</th>
                </tr>
              </thead>
              <tbody>
                {(users.data?.content ?? []).map((user) => (
                  <tr key={user.id} className="border-t border-stone-100">
                    <td className="p-1">{user.fullName}</td>
                    <td className="p-1 text-xs text-stone-500">{user.email}</td>
                    <td className="p-1">
                      <Select value={user.role} onChange={(event) => updateRole.mutate({ id: user.id, role: event.target.value })}>
                        {ROLES.map((role) => (
                          <option key={role} value={role}>
                            {ROLE_LABELS[role]}
                          </option>
                        ))}
                      </Select>
                    </td>
                    <td className="p-1">
                      <span className={user.enabled ? "text-emerald-700" : "text-red-700"}>
                        {user.enabled ? "مفعّل" : "معطّل"}
                      </span>
                    </td>
                    <td className="p-1">
                      <Button variant={user.enabled ? "danger" : "primary"}
                        onClick={() => toggleEnabled.mutate({ id: user.id, enabled: !user.enabled })}>
                        {user.enabled ? "تعطيل" : "تفعيل"}
                      </Button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">الفئات</h2>
        <div className="flex flex-col gap-2 sm:flex-row">
          <Input placeholder="الاسم العربي" value={category.nameAr}
            onChange={(event) => setCategory({ ...category, nameAr: event.target.value })} />
          <Input placeholder="English name" value={category.nameEn}
            onChange={(event) => setCategory({ ...category, nameEn: event.target.value })} />
          <Input placeholder="slug (اختياري)" value={category.slug}
            onChange={(event) => setCategory({ ...category, slug: event.target.value })} />
          <Button onClick={() => createCategory.mutate()} disabled={!category.nameAr.trim() || createCategory.isPending}>
            إضافة
          </Button>
        </div>
        <ul className="flex flex-wrap gap-2 text-sm">
          {(categories.data ?? []).map((item) => (
            <li key={item.id} className="flex items-center gap-2 rounded-full bg-stone-100 px-3 py-1">
              {item.nameAr}
              <button className="text-red-600" aria-label={`حذف الفئة ${item.nameAr}`} onClick={() => deleteCategory.mutate(item.id)}>
                ×
              </button>
            </li>
          ))}
        </ul>
      </Card>

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">إعدادات المنصة</h2>
        {settings.isLoading ? (
          <Loading />
        ) : (
          <div className="grid grid-cols-1 gap-2 sm:grid-cols-3">
            {Object.entries({ ...(settings.data ?? {}), ...settingsDraft }).map(([key, value]) => (
              <Field key={key} label={key}>
                <Input value={String(value)} onChange={(event) => setSettingsDraft({ ...settingsDraft, [key]: event.target.value })} />
              </Field>
            ))}
          </div>
        )}
        <Button className="w-fit" onClick={() => saveSettings.mutate()} disabled={saveSettings.isPending || Object.keys(settingsDraft).length === 0}>
          حفظ الإعدادات
        </Button>
        <p className="text-xs text-stone-500">
          القيم المسموح تعديلها: commission_bps, reservation_ttl_minutes, payment_verification_grace_hours,
          dispute_window_days, settlement_min_minor, currency_code.
        </p>
      </Card>

      <Card className="flex flex-col gap-3">
        <h2 className="font-semibold text-stone-800">سجل التدقيق</h2>
        {audit.isLoading ? (
          <Loading />
        ) : audit.data?.content.length ? (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[640px] text-sm">
              <thead className="text-stone-500">
                <tr>
                  <th className="p-1 text-right">الإجراء</th>
                  <th className="p-1 text-right">الكيان</th>
                  <th className="p-1 text-right">التفاصيل</th>
                  <th className="p-1 text-right">التاريخ</th>
                </tr>
              </thead>
              <tbody>
                {audit.data.content.map((entry) => (
                  <tr key={entry.id} className="border-t border-stone-100">
                    <td className="p-1 font-mono text-xs">{entry.action}</td>
                    <td className="p-1 text-xs">{entry.entityType ?? "—"}</td>
                    <td className="p-1 text-xs text-stone-500">{entry.details ?? "—"}</td>
                    <td className="p-1 text-xs text-stone-500">{formatDate(entry.createdAt)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <Empty label="لا توجد سجلات" />
        )}
      </Card>
    </div>
  );
}

export default function AdminPlatformPage() {
  return (
    <RequireAuth roles={["PLATFORM_ADMIN"]}>
      <PlatformView />
    </RequireAuth>
  );
}
