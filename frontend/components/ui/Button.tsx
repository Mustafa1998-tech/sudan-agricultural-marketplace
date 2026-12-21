import type { ButtonHTMLAttributes } from "react";

const styles: Record<string, string> = {
  primary: "bg-emerald-700 text-white hover:bg-emerald-800 disabled:bg-emerald-300",
  outline: "border border-emerald-700 text-emerald-800 hover:bg-emerald-50 disabled:opacity-50",
  danger: "bg-red-600 text-white hover:bg-red-700 disabled:bg-red-300",
  neutral: "bg-stone-800 text-white hover:bg-stone-700 disabled:bg-stone-400",
  ghost: "text-stone-700 hover:bg-stone-100 disabled:opacity-50",
};

export function Button({
  variant = "primary",
  className = "",
  ...props
}: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: keyof typeof styles }) {
  return (
    <button
      className={`inline-flex items-center justify-center gap-1 rounded-md px-3 py-1.5 text-sm font-medium transition focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-emerald-700 active:scale-[0.98] disabled:cursor-not-allowed ${styles[variant]} ${className}`}
      {...props}
    />
  );
}
