import { Badge } from "./ui/Card";

const ORDER_TONES: Record<string, "green" | "red" | "amber" | "blue" | "stone"> = {
  COMPLETED: "green",
  PAID: "green",
  VERIFIED: "green",
  PUBLISHED: "green",
  APPROVED: "green",
  REJECTED: "red",
  CANCELLED: "red",
  FAILED: "red",
  SUSPENDED: "red",
  DISPUTED: "amber",
  PENDING: "amber",
  UNDER_REVIEW: "amber",
  PENDING_VERIFICATION: "amber",
  AWAITING_PAYMENT: "amber",
  ACCEPTED: "blue",
  PREPARING: "blue",
  READY_FOR_DELIVERY: "blue",
  IN_DELIVERY: "blue",
  PROCESSING: "blue",
};

export function StatusBadge({ status, labels }: { status: string; labels: Record<string, string> }) {
  return <Badge tone={ORDER_TONES[status] ?? "stone"}>{labels[status] ?? status}</Badge>;
}
