import Link from "next/link";
import { formatMoney } from "@/lib/format";
import { UNIT_LABELS } from "@/lib/status";
import type { Product } from "@/lib/types";

export function ProductCard({ product }: { product: Product }) {
  return (
    <Link
      href={`/products/${product.id}`}
      className="group flex flex-col rounded-lg border border-stone-200 bg-white p-4 shadow-sm transition hover:border-emerald-300 hover:shadow"
    >
      <div className="mb-2 flex h-28 items-center justify-center overflow-hidden rounded-md bg-gradient-to-br from-emerald-50 to-emerald-100 text-3xl font-bold text-emerald-700">
        {product.imageUrl ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={product.imageUrl} alt={product.name} className="h-full w-full object-cover" />
        ) : (
          <span aria-hidden>{product.name.trim().charAt(0)}</span>
        )}
      </div>
      <h3 className="font-semibold text-stone-800 group-hover:text-emerald-800">{product.name}</h3>
      <p className="text-sm text-stone-500">{product.storeName ?? "متجر"}</p>
      <div className="mt-auto flex items-center justify-between pt-2">
        <span className="font-bold text-emerald-800">
          {formatMoney(product.priceMinor)} / {UNIT_LABELS[product.unit] ?? product.unit}
        </span>
        <span className={`text-xs ${product.availableQty > 0 ? "text-stone-500" : "text-red-600"}`}>
          {product.availableQty > 0 ? `متاح ${product.availableQty}` : "نفدت الكمية"}
        </span>
      </div>
    </Link>
  );
}
