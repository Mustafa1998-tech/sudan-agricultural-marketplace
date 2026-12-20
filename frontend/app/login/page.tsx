"use client";

import { Suspense, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { useAuth } from "@/lib/auth";
import { Button } from "@/components/ui/Button";
import { Field, Input } from "@/components/ui/Input";
import { Card } from "@/components/ui/Card";
import { ErrorBox } from "@/components/States";

const schema = z.object({
  email: z.string().email("بريد إلكتروني غير صالح"),
  password: z.string().min(1, "كلمة المرور مطلوبة"),
});

type FormValues = z.infer<typeof schema>;

export function homeForRole(role: string): string {
  switch (role) {
    case "SELLER":
      return "/seller";
    case "OPERATIONS_ADMIN":
      return "/admin/ops";
    case "FINANCIAL_ADMIN":
      return "/admin/finance";
    case "PLATFORM_ADMIN":
      return "/admin/platform";
    default:
      return "/buyer";
  }
}

function LoginInner() {
  const { login } = useAuth();
  const router = useRouter();
  const params = useSearchParams();
  const [serverError, setServerError] = useState<string | null>(null);
  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm<FormValues>({ resolver: zodResolver(schema) });

  const onSubmit = async (values: FormValues) => {
    setServerError(null);
    try {
      const user = await login(values.email, values.password);
      router.push(params.get("next") || homeForRole(user.role));
    } catch (error) {
      setServerError((error as Error).message);
    }
  };

  return (
    <div className="mx-auto max-w-md">
      <Card>
        <h1 className="mb-4 text-lg font-bold text-stone-800">تسجيل الدخول</h1>
        {serverError ? <div className="mb-3"><ErrorBox message={serverError} /></div> : null}
        <form className="flex flex-col gap-3" onSubmit={handleSubmit(onSubmit)}>
          <Field label="البريد الإلكتروني">
            <Input type="email" {...register("email")} placeholder="you@example.com" />
            {errors.email ? <span className="text-xs text-red-600">{errors.email.message}</span> : null}
          </Field>
          <Field label="كلمة المرور">
            <Input type="password" {...register("password")} />
            {errors.password ? <span className="text-xs text-red-600">{errors.password.message}</span> : null}
          </Field>
          <Button type="submit" disabled={isSubmitting}>
            {isSubmitting ? "جارٍ الدخول…" : "دخول"}
          </Button>
        </form>
        <p className="mt-4 text-sm text-stone-600">
          لا تملك حساباً؟{" "}
          <Link href="/register" className="text-emerald-700 hover:underline">
            سجّل الآن
          </Link>
        </p>
      </Card>
    </div>
  );
}

export default function LoginPage() {
  return (
    <Suspense fallback={<div className="py-10 text-center text-sm text-stone-500">جارٍ التحميل…</div>}>
      <LoginInner />
    </Suspense>
  );
}
