import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "DELOS — Build your startup. Earn while you build.",
  description: "Turn your skills into opportunities and build alongside ambitious founders.",
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en" className="h-full antialiased">
      <body className="min-h-full flex flex-col">{children}</body>
    </html>
  );
}
