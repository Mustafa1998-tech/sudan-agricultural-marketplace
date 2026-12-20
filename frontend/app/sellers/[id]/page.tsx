"use client";

import { useParams } from "next/navigation";
import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api";
import type { Product } from "@/lib/types";
import { ProductCard } from "@/components/ProductCard";
import { Empty, ErrorBox, Loading } from "@/components/States";
import { Card } from "@/components/ui/Card";

interface SellerDetail {
  seller: {
    id: string;
    businessName: string;
    description?: string | null;
    city?: string | null;
    store?: { id: string; name: string; slug: string; city?: string | null } | null;
  };
  products: Product[];
}

export default function PublicSellerPage() {
  const params = useParams<{ id: string }>();
  const { data, isLoading, error } = useQuery({
    queryKey: ["public-seller", params.id],
    queryFn: () => api<SellerDetail>(`/public/sellers/${params.id}`),
  });

  if (isLoading) return <Loading />;
  if (error) return <ErrorBox message={(error as Error).message} />;
  if (!data) return <Empty />;

  return (
    <div className="flex flex-col gap-5">
      <Card>
        <h1 className="text-xl font-bold text-stone-800">{data.seller.businessName}</h1>
        {data.seller.city ? <p className="text-sm text-stone-500">{data.seller.city}</p> : null}
        {data.seller.description ? <p className="mt-2 text-sm text-stone-600">{data.seller.description}</p> : null}
      </Card>
      <h2 className="font-semibold text-stone-800">منتجات البائع</h2>
      {data.products.length > 0 ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {data.products.map((product) => (
            <ProductCard key={product.id} product={product} />
          ))}
        </div>
      ) : (
        <Empty label="لا توجد منتجات منشورة" />
      )}
    </div>
  );
}
