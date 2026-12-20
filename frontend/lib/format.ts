export function formatMoney(minor: number | null | undefined): string {
  const value = (minor ?? 0) / 100;
  return `${value.toLocaleString("ar-SD", { maximumFractionDigits: 2 })} ج.س`;
}

export function formatDate(value?: string | null): string {
  if (!value) return "—";
  try {
    return new Date(value).toLocaleString("ar-SD", {
      dateStyle: "medium",
      timeStyle: "short",
    });
  } catch {
    return value;
  }
}

export function shortId(id?: string | null): string {
  if (!id) return "—";
  return id.slice(0, 8);
}
