"use client";

import { Suspense, useState } from "react";
import { useSearchParams } from "next/navigation";
import { useQuery } from "@tanstack/react-query";
import { api, qs } from "@/lib/api";
import type { Category, Page, Product } from "@/lib/types";
import { ProductCard } from "@/components/ProductCard";
import { Empty, ErrorBox, Loading } from "@/components/States";
import { Button } from "@/components/ui/Button";
import { Input, Select } from "@/components/ui/Input";

function SearchInner() {
  const params = useSearchParams();
  const [q, setQ] = useState(params.get("q") ?? "");
  const [categoryId, setCategoryId] = useState(params.get("categoryId") ?? "");
  const [filters, setFilters] = useState({ q: params.get("q") ?? "", categoryId: params.get("categoryId") ?? "" });
  const [pageIndex, setPageIndex] = useState(0);

  const categories = useQuery({
    queryKey: ["categories"],
    queryFn: () => api<Category[]>("/public/categories"),
  });

  const products = useQuery({
    queryKey: ["public-products", filters, pageIndex],
    queryFn: () => api<Page<Product>>(`/public/products${qs({ ...filters, page: pageIndex, size: 24 })}`),
  });

  return (
    <div className="flex flex-col gap-5">
      <h1 className="text-xl font-bold text-stone-800">البحث في المنتجات</h1>
      <form
        className="flex flex-col gap-2 rounded-lg border border-stone-200 bg-white p-4 sm:flex-row"
        onSubmit={(event) => {
          event.preventDefault();
          setPageIndex(0);
          setFilters({ q, categoryId });
        }}
      >
        <Input placeholder="اسم المنتج…" value={q} onChange={(event) => setQ(event.target.value)} className="flex-1" />
        <Select value={categoryId} onChange={(event) => setCategoryId(event.target.value)} className="sm:w-56">
          <option value="">كل الفئات</option>
          {(categories.data ?? []).map((category) => (
            <option key={category.id} value={category.id}>
              {category.nameAr}
            </option>
          ))}
        </Select>
        <Button type="submit">بحث</Button>
      </form>

      {products.isLoading ? (
        <Loading />
      ) : products.error ? (
        <ErrorBox message={(products.error as Error).message} />
      ) : products.data && products.data.content.length > 0 ? (
        <>
          <p className="text-sm text-stone-500">عدد النتائج: {products.data.totalElements}</p>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {products.data.content.map((product) => (
              <ProductCard key={product.id} product={product} />
            ))}
          </div>
          {products.data.totalPages > 1 ? (
            <div className="flex items-center justify-center gap-3">
              <Button variant="outline" disabled={pageIndex === 0} onClick={() => setPageIndex((p) => Math.max(0, p - 1))}>
                السابق
              </Button>
              <span className="text-sm text-stone-600">
                صفحة {pageIndex + 1} من {products.data.totalPages}
              </span>
              <Button
                variant="outline"
                disabled={pageIndex + 1 >= products.data.totalPages}
                onClick={() => setPageIndex((p) => p + 1)}
              >
                التالي
              </Button>
            </div>
          ) : null}
        </>
      ) : (
        <Empty label="لا توجد نتائج مطابقة" />
      )}
    </div>
  );
}

export default function SearchPage() {
  return (
    <Suspense fallback={<Loading />}>
      <SearchInner />
    </Suspense>
  );
}
