"use client";

import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { useAuth } from "@/lib/auth";
import { Button } from "@/components/ui/Button";
import { Field, Input, Select } from "@/components/ui/Input";
import { Card } from "@/components/ui/Card";
import { ErrorBox } from "@/components/States";
import { homeForRole } from "@/app/login/page";

const schema = z.object({
  fullName: z.string().min(2, "الاسم مطلوب"),
  email: z.string().email("بريد إلكتروني غير صالح"),
  phone: z.string().optional(),
  password: z.string().min(8, "كلمة المرور 8 أحرف على الأقل"),
  accountType: z.enum(["INDIVIDUAL", "BUSINESS"]),
  businessName: z.string().optional(),
  desiredRole: z.enum(["BUYER", "SELLER"]),
});

type FormValues = z.infer<typeof schema>;

export default function RegisterPage() {
  const { register: registerUser } = useAuth();
  const router = useRouter();
  const [serverError, setServerError] = useState<string | null>(null);
  const {
    register,
    handleSubmit,
    watch,
    formState: { errors, isSubmitting },
  } = useForm<FormValues>({
    resolver: zodResolver(schema),
    defaultValues: { accountType: "INDIVIDUAL", desiredRole: "BUYER" },
  });
  const accountType = watch("accountType");

  const onSubmit = async (values: FormValues) => {
    setServerError(null);
    try {
      const user = await registerUser(values);
      router.push(homeForRole(user.role));
    } catch (error) {
      setServerError((error as Error).message);
    }
  };

  return (
    <div className="mx-auto max-w-lg">
      <Card>
        <h1 className="mb-4 text-lg font-bold text-stone-800">إنشاء حساب</h1>
        {serverError ? <div className="mb-3"><ErrorBox message={serverError} /></div> : null}
        <form className="grid grid-cols-1 gap-3 sm:grid-cols-2" onSubmit={handleSubmit(onSubmit)}>
          <Field label="الاسم الكامل">
            <Input {...register("fullName")} />
            {errors.fullName ? <span className="text-xs text-red-600">{errors.fullName.message}</span> : null}
          </Field>
          <Field label="رقم الهاتف (اختياري)">
            <Input {...register("phone")} placeholder="+249…" />
          </Field>
          <Field label="البريد الإلكتروني">
            <Input type="email" {...register("email")} />
            {errors.email ? <span className="text-xs text-red-600">{errors.email.message}</span> : null}
          </Field>
          <Field label="كلمة المرور">
            <Input type="password" {...register("password")} />
            {errors.password ? <span className="text-xs text-red-600">{errors.password.message}</span> : null}
          </Field>
          <Field label="نوع الحساب">
            <Select {...register("accountType")}>
              <option value="INDIVIDUAL">فرد</option>
              <option value="BUSINESS">منشأة تجارية</option>
            </Select>
          </Field>
          {accountType === "BUSINESS" ? (
            <Field label="اسم المنشأة">
              <Input {...register("businessName")} />
            </Field>
          ) : null}
          <Field label="التسجيل كـ">
            <Select {...register("desiredRole")}>
              <option value="BUYER">مشتري</option>
              <option value="SELLER">بائع / مزارع</option>
            </Select>
          </Field>
          <div className="sm:col-span-2">
            <Button type="submit" disabled={isSubmitting} className="w-full">
              {isSubmitting ? "جارٍ التسجيل…" : "تسجيل"}
            </Button>
          </div>
        </form>
        <p className="mt-4 text-sm text-stone-600">
          لديك حساب؟{" "}
          <Link href="/login" className="text-emerald-700 hover:underline">
            دخول
          </Link>
        </p>
      </Card>
    </div>
  );
}
