"use client";

import Link from "next/link";
import { useQuery } from "@tanstack/react-query";
import { api } from "@/lib/api";
import type { PublicStore } from "@/lib/types";
import { Empty, ErrorBox, Loading } from "@/components/States";
import { Card } from "@/components/ui/Card";

export default function StoresPage() {
  const { data, isLoading, error } = useQuery({
    queryKey: ["public-stores"],
    queryFn: () => api<PublicStore[]>("/public/stores"),
  });

  return (
    <div className="flex flex-col gap-4">
      <h1 className="text-xl font-bold text-stone-800">المتاجر</h1>
      {isLoading ? (
        <Loading />
      ) : error ? (
        <ErrorBox message={(error as Error).message} />
      ) : data && data.length > 0 ? (
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {data.map((entry) => (
            <Link key={entry.store.id} href={`/stores/${entry.store.id}`}>
              <Card className="h-full transition hover:border-emerald-300">
                <h2 className="font-semibold text-stone-800">{entry.store.name}</h2>
                <p className="text-sm text-stone-500">{entry.sellerName}</p>
                {entry.store.city ? <p className="mt-1 text-xs text-stone-500">{entry.store.city}</p> : null}
                {entry.store.description ? (
                  <p className="mt-2 line-clamp-2 text-sm text-stone-600">{entry.store.description}</p>
                ) : null}
              </Card>
            </Link>
          ))}
        </div>
      ) : (
        <Empty label="لا توجد متاجر بعد" />
      )}
    </div>
  );
}
