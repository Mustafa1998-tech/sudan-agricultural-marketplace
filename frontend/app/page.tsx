"use client";

import Link from "next/link";
import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api";
import type { Category, Page, Product } from "@/lib/types";
import { ProductCard } from "@/components/ProductCard";
import { Empty, ErrorBox, Loading } from "@/components/States";

export default function HomePage() {
  const categories = useQuery({
    queryKey: ["categories"],
    queryFn: () => api<Category[]>("/public/categories"),
  });
  const products = useQuery({
    queryKey: ["public-products", "home"],
    queryFn: () => api<Page<Product>>("/public/products?size=12"),
  });

  return (
    <div className="flex flex-col gap-8">
      <section className="rounded-xl bg-emerald-800 px-6 py-10 text-white">
        <h1 className="text-2xl font-bold sm:text-3xl">سوق السودان الزراعي</h1>
        <p className="mt-2 max-w-2xl text-emerald-50">
          منصة تجارة متعددة البائعين للمحاصيل والمنتجات الزراعية والحيوانية والبذور والمعدات — تبدأ من دنقلا
          والولاية الشمالية، وتتوسع لبقية السودان.
        </p>
        <div className="mt-4 flex flex-wrap gap-2">
          <Link href="/search" className="rounded-md bg-white px-4 py-2 text-sm font-medium text-emerald-800 hover:bg-emerald-50">
            تصفح المنتجات
          </Link>
          <Link href="/register" className="rounded-md border border-white/60 px-4 py-2 text-sm font-medium text-white hover:bg-emerald-700">
            سجّل كبائع أو مشتري
          </Link>
        </div>
      </section>

      <section>
        <h2 className="mb-3 text-lg font-semibold text-stone-800">الفئات</h2>
        {categories.isLoading ? (
          <Loading />
        ) : categories.error ? (
          <ErrorBox message={(categories.error as Error).message} />
        ) : (
          <div className="flex flex-wrap gap-2">
            {(categories.data ?? []).map((category) => (
              <Link
                key={category.id}
                href={`/search?categoryId=${category.id}`}
                className="rounded-full border border-stone-200 bg-white px-4 py-1.5 text-sm text-stone-700 hover:border-emerald-400 hover:text-emerald-800"
              >
                {category.nameAr}
              </Link>
            ))}
          </div>
        )}
      </section>

      <section>
        <div className="mb-3 flex items-center justify-between">
          <h2 className="text-lg font-semibold text-stone-800">أحدث المنتجات</h2>
          <Link href="/search" className="text-sm text-emerald-700 hover:underline">
            عرض الكل
          </Link>
        </div>
        {products.isLoading ? (
          <Loading />
        ) : products.error ? (
          <ErrorBox message={(products.error as Error).message} />
        ) : products.data && products.data.content.length > 0 ? (
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {products.data.content.map((product) => (
              <ProductCard key={product.id} product={product} />
            ))}
          </div>
        ) : (
          <Empty label="لا توجد منتجات منشورة بعد" />
        )}
      </section>
    </div>
  );
}
