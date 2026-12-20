"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { api } from "@/lib/api";
import { formatDate } from "@/lib/format";
import type { Notification, Page } from "@/lib/types";
import { RequireAuth } from "@/components/RequireAuth";
import { Button } from "@/components/ui/Button";
import { Card } from "@/components/ui/Card";
import { Empty, ErrorBox, Loading } from "@/components/States";

function NotificationsView() {
  const queryClient = useQueryClient();
  const notifications = useQuery({
    queryKey: ["notifications"],
    queryFn: () => api<Page<Notification>>("/notifications?size=50"),
  });
  const markRead = useMutation({
    mutationFn: (id: string) => api(`/notifications/${id}/read`, { method: "PUT" }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["notifications"] });
      queryClient.invalidateQueries({ queryKey: ["notifications-unread"] });
    },
  });

  if (notifications.isLoading) return <Loading />;
  if (notifications.error) return <ErrorBox message={(notifications.error as Error).message} />;
  if (!notifications.data || notifications.data.content.length === 0) return <Empty label="لا توجد إشعارات" />;

  return (
    <div className="flex flex-col gap-2">
      {notifications.data.content.map((notification) => (
        <Card key={notification.id} className={`flex flex-wrap items-center justify-between gap-2 ${notification.isRead ? "opacity-60" : ""}`}>
          <div>
            <p className="font-medium text-stone-800">{notification.title}</p>
            {notification.body ? <p className="text-sm text-stone-600">{notification.body}</p> : null}
            <p className="text-xs text-stone-400">{formatDate(notification.createdAt)}</p>
          </div>
          {!notification.isRead ? (
            <Button variant="ghost" onClick={() => markRead.mutate(notification.id)}>
              تعليم كمقروء
            </Button>
          ) : null}
        </Card>
      ))}
    </div>
  );
}

export default function NotificationsPage() {
  return (
    <RequireAuth>
      <h1 className="mb-4 text-xl font-bold text-stone-800">الإشعارات</h1>
      <NotificationsView />
    </RequireAuth>
  );
}
