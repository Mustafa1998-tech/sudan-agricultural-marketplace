import type { Metadata } from "next";
import "./globals.css";
import { Providers } from "./providers";
import { Header } from "@/components/layout/Header";
import { Footer } from "@/components/layout/Footer";

export const metadata: Metadata = {
  title: "سوق السودان الزراعي",
  description: "منصة تبادل المحاصيل والمنتجات الزراعية بين المزارعين والتجار والمشترين في السودان",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ar" dir="rtl">
      <body className="min-h-screen flex flex-col">
        <a
          href="#main-content"
          className="sr-only focus:not-sr-only focus:absolute focus:top-2 focus:right-2 focus:z-50 focus:rounded-md focus:bg-emerald-700 focus:px-3 focus:py-1 focus:text-white"
        >
          تجاوز إلى المحتوى
        </a>
        <Providers>
          <Header />
          <main id="main-content" className="flex-1 w-full max-w-6xl mx-auto px-4 py-6">
            {children}
          </main>
          <Footer />
        </Providers>
      </body>
    </html>
  );
}
