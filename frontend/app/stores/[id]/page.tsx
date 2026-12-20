"use client";

import { useParams } from "next/navigation";
import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api";
import type { Page, Product, PublicStore } from "@/lib/types";
import { ProductCard } from "@/components/ProductCard";
import { Empty, ErrorBox, Loading } from "@/components/States";
import { Card } from "@/components/ui/Card";

interface StoreDetail {
  store: PublicStore;
  products: Product[];
}

export default function StorePage() {
  const params = useParams<{ id: string }>();
  const { data, isLoading, error } = useQuery({
    queryKey: ["store", params.id],
    queryFn: () => api<StoreDetail>(`/public/stores/${params.id}`),
  });

  if (isLoading) return <Loading />;
  if (error) return <ErrorBox message={(error as Error).message} />;
  if (!data) return <Empty />;

  return (
    <div className="flex flex-col gap-5">
      <Card>
        <h1 className="text-xl font-bold text-stone-800">{data.store.store.name}</h1>
        <p className="text-sm text-stone-500">{data.store.sellerName}</p>
        {data.store.store.city ? <p className="text-xs text-stone-500">{data.store.store.city}</p> : null}
        {data.store.store.description ? (
          <p className="mt-2 text-sm text-stone-600">{data.store.store.description}</p>
        ) : null}
      </Card>
      <h2 className="font-semibold text-stone-800">منتجات المتجر</h2>
      {data.products.length > 0 ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {data.products.map((product) => (
            <ProductCard key={product.id} product={product} />
          ))}
        </div>
      ) : (
        <Empty label="لا توجد منتجات منشورة في هذا المتجر" />
      )}
    </div>
  );
}
