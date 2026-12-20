"use client";

import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api, qs } from "@/lib/api";
import { formatMoney } from "@/lib/format";
import { ORDER_STATUS, PRODUCT_STATUS, SELLER_STATUS } from "@/lib/status";
import type { Page, ParentOrder, Product, SellerProfile } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { StatusBadge } from "@/components/StatusBadge";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Input, Select } from "@/components/ui/Input";
import { Empty, ErrorBox, Loading, SuccessBox } from "@/components/States";

type Tab = "sellers" | "products" | "orders";

function OpsView() {
  const queryClient = useQueryClient();
  const [tab, setTab] = useState<Tab>("sellers");
  const [sellerStatus, setSellerStatus] = useState("PENDING_VERIFICATION");
  const [productStatus, setProductStatus] = useState("UNDER_REVIEW");
  const [reason, setReason] = useState("");
  const [message, setMessage] = useState<string | null>(null);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [resolution, setResolution] = useState<Record<string, { resolution: string; reason: string }>>({});

  const sellers = useQuery({
    queryKey: ["admin-sellers", sellerStatus],
    queryFn: () => api<Page<SellerProfile>>(`/admin/sellers${qs({ status: sellerStatus, size: 50 })}`),
    enabled: tab === "sellers",
  });
  const products = useQuery({
    queryKey: ["admin-products", productStatus],
    queryFn: () => api<Page<Product>>(`/admin/products${qs({ status: productStatus, size: 50 })}`),
    enabled: tab === "products",
  });
  const orders = useQuery({
    queryKey: ["admin-orders"],
    queryFn: () => api<Page<ParentOrder>>("/admin/orders?size=30"),
    enabled: tab === "orders",
  });

  const action = useMutation({
    mutationFn: ({ path, body }: { path: string; body?: unknown }) =>
      api(path, { method: "POST", body: body ? JSON.stringify(body) : undefined }),
    onSuccess: () => {
      setMessage("تم تنفيذ الإجراء");
      setErrorMessage(null);
      setReason("");
      queryClient.invalidateQueries({ queryKey: ["admin-sellers"] });
      queryClient.invalidateQueries({ queryKey: ["admin-products"] });
      queryClient.invalidateQueries({ queryKey: ["admin-orders"] });
    },
    onError: (error: Error) => {
      setMessage(null);
      setErrorMessage(error.message);
    },
  });

  return (
    <div className="flex flex-col gap-4">
      <h1 className="text-xl font-bold text-stone-800">لوحة العمليات</h1>
      {message ? <SuccessBox message={message} /> : null}
      {errorMessage ? <ErrorBox message={errorMessage} /> : null}

      <div className="flex flex-wrap gap-2">
        {(
          [
            ["sellers", "اعتماد البائعين"],
            ["products", "مراجعة المنتجات"],
            ["orders", "متابعة الطلبات"],
          ] as [Tab, string][]
        ).map(([value, label]) => (
          <Button key={value} variant={tab === value ? "primary" : "outline"} onClick={() => setTab(value)}>
            {label}
          </Button>
        ))}
      </div>

      {tab !== "orders" ? (
        <div className="flex flex-wrap gap-2">
          <Input placeholder="سبب الرفض (يُستخدم عند الرفض)" value={reason}
            onChange={(event) => setReason(event.target.value)} className="max-w-md" />
        </div>
      ) : null}

      {tab === "sellers" ? (
        <Card className="flex flex-col gap-3">
          <Select value={sellerStatus} onChange={(event) => setSellerStatus(event.target.value)} className="w-56">
            {Object.keys(SELLER_STATUS).map((status) => (
              <option key={status} value={status}>
                {SELLER_STATUS[status]}
              </option>
            ))}
          </Select>
          {sellers.isLoading ? (
            <Loading />
          ) : sellers.data?.content.length ? (
            sellers.data.content.map((seller) => (
              <div key={seller.id} className="flex flex-wrap items-center justify-between gap-2 rounded-md bg-stone-50 px-3 py-2">
                <div>
                  <p className="font-medium text-stone-800">{seller.businessName}</p>
                  <p className="text-xs text-stone-500">{seller.city} · {seller.contactPhone ?? "—"}</p>
                </div>
                <StatusBadge status={seller.status} labels={SELLER_STATUS} />
                <div className="flex flex-wrap gap-1">
                  {seller.status === "PENDING_VERIFICATION" || seller.status === "REGISTERED" ? (
                    <>
                      <Button onClick={() => action.mutate({ path: `/admin/sellers/${seller.id}/approve` })}>اعتماد</Button>
                      <Button variant="danger" disabled={!reason.trim()}
                        onClick={() => action.mutate({ path: `/admin/sellers/${seller.id}/reject`, body: { reason } })}>
                        رفض
                      </Button>
                    </>
                  ) : null}
                  {seller.status === "APPROVED" ? (
                    <Button variant="danger" onClick={() => action.mutate({ path: `/admin/sellers/${seller.id}/suspend` })}>
                      تعليق
                    </Button>
                  ) : null}
                  {seller.status === "SUSPENDED" ? (
                    <Button onClick={() => action.mutate({ path: `/admin/sellers/${seller.id}/reinstate` })}>إعادة تفعيل</Button>
                  ) : null}
                </div>
              </div>
            ))
          ) : (
            <Empty label="لا يوجد بائعون في هذه الحالة" />
          )}
        </Card>
      ) : null}

      {tab === "products" ? (
        <Card className="flex flex-col gap-3">
          <Select value={productStatus} onChange={(event) => setProductStatus(event.target.value)} className="w-56">
            {Object.keys(PRODUCT_STATUS).map((status) => (
              <option key={status} value={status}>
                {PRODUCT_STATUS[status]}
              </option>
            ))}
          </Select>
          {products.isLoading ? (
            <Loading />
          ) : products.data?.content.length ? (
            products.data.content.map((product) => (
              <div key={product.id} className="flex flex-wrap items-center justify-between gap-2 rounded-md bg-stone-50 px-3 py-2">
                <div>
                  <p className="font-medium text-stone-800">{product.name}</p>
                  <p className="text-xs text-stone-500">
                    {product.storeName} · {formatMoney(product.priceMinor)}
                  </p>
                </div>
                <StatusBadge status={product.status} labels={PRODUCT_STATUS} />
                <div className="flex flex-wrap gap-1">
                  {product.status === "UNDER_REVIEW" ? (
                    <>
                      <Button onClick={() => action.mutate({ path: `/admin/products/${product.id}/approve` })}>نشر</Button>
                      <Button variant="danger" disabled={!reason.trim()}
                        onClick={() => action.mutate({ path: `/admin/products/${product.id}/reject`, body: { reason } })}>
                        رفض
                      </Button>
                    </>
                  ) : null}
                  {product.status === "PUBLISHED" ? (
                    <Button variant="danger" onClick={() => action.mutate({ path: `/admin/products/${product.id}/suspend` })}>
                      تعليق
                    </Button>
                  ) : null}
                </div>
              </div>
            ))
          ) : (
            <Empty label="لا توجد منتجات في هذه الحالة" />
          )}
        </Card>
      ) : null}

      {tab === "orders" ? (
        <div className="flex flex-col gap-2">
          {orders.isLoading ? (
            <Loading />
          ) : orders.data?.content.length ? (
            orders.data.content.map((order) => (
              <Card key={order.id} className="flex flex-col gap-2">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="text-sm text-stone-500">طلب {order.id.slice(0, 8)}</span>
                  <StatusBadge status={order.status} labels={ORDER_STATUS} />
                  <span className="font-medium text-emerald-800">{formatMoney(order.totalMinor)}</span>
                </div>
                {order.sellerOrders.map((sellerOrder) => (
                  <div key={sellerOrder.id} className="rounded-md bg-stone-50 px-3 py-2 text-sm">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <span>{sellerOrder.storeName}</span>
                      <StatusBadge status={sellerOrder.status} labels={ORDER_STATUS} />
                      <span>{formatMoney(sellerOrder.subtotalMinor)}</span>
                    </div>
                    {sellerOrder.status === "DISPUTED" ? (
                      <div className="mt-2 flex flex-col gap-2 sm:flex-row">
                        <Select
                          value={resolution[sellerOrder.id]?.resolution ?? "COMPLETED"}
                          onChange={(event) =>
                            setResolution({
                              ...resolution,
                              [sellerOrder.id]: {
                                resolution: event.target.value,
                                reason: resolution[sellerOrder.id]?.reason ?? "",
                              },
                            })
                          }
                          className="sm:w-40"
                        >
                          <option value="COMPLETED">إتمام الطلب</option>
                          <option value="REFUNDED">استرداد</option>
                          <option value="CANCELLED">إلغاء</option>
                        </Select>
                        <Input
                          placeholder="حيثيات القرار (إلزامي)"
                          value={resolution[sellerOrder.id]?.reason ?? ""}
                          onChange={(event) =>
                            setResolution({
                              ...resolution,
                              [sellerOrder.id]: {
                                resolution: resolution[sellerOrder.id]?.resolution ?? "COMPLETED",
                                reason: event.target.value,
                              },
                            })
                          }
                          className="flex-1"
                        />
                        <Button
                          disabled={!(resolution[sellerOrder.id]?.reason ?? "").trim() || action.isPending}
                          onClick={() =>
                            action.mutate({
                              path: `/admin/orders/${sellerOrder.id}/resolve-dispute`,
                              body: {
                                resolution: resolution[sellerOrder.id]?.resolution ?? "COMPLETED",
                                reason: resolution[sellerOrder.id]?.reason ?? "",
                              },
                            })
                          }
                        >
                          تنفيذ القرار
                        </Button>
                      </div>
                    ) : null}
                  </div>
                ))}
              </Card>
            ))
          ) : (
            <Empty label="لا توجد طلبات" />
          )}
        </div>
      ) : null}
    </div>
  );
}

export default function AdminOpsPage() {
  return (
    <RequireAuth roles={["OPERATIONS_ADMIN", "PLATFORM_ADMIN"]}>
      <OpsView />
    </RequireAuth>
  );
}
