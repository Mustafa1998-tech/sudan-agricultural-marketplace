export function Loading({ label = "جارٍ التحميل…" }: { label?: string }) {
  return (
    <div className="flex flex-col gap-2 py-4" aria-busy="true">
      <span className="sr-only">{label}</span>
      <div className="skeleton h-5 w-1/3" />
      <div className="skeleton h-16 w-full" />
      <div className="skeleton h-16 w-full" />
    </div>
  );
}

export function Empty({ label = "لا توجد بيانات بعد" }: { label?: string }) {
  return (
    <div className="rounded-lg border border-dashed border-stone-300 py-10 text-center text-sm text-stone-500">
      {label}
    </div>
  );
}

export function ErrorBox({ message }: { message: string }) {
  return (
    <div
      role="alert"
      aria-live="assertive"
      className="rounded-lg border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-800"
    >
      {message}
    </div>
  );
}

export function SuccessBox({ message }: { message: string }) {
  return (
    <div
      role="status"
      aria-live="polite"
      className="rounded-lg border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800"
    >
      {message}
    </div>
  );
}
