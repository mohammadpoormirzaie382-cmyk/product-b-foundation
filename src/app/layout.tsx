// Phase 1 scaffold only. No Stage 3 screens, no navigation shell, no
// design-system tokens are implemented here yet — that begins in Phase 3+
// (frontend shell can start alongside Phase 3 per Stage 6 §22's
// parallelizable-tracks note). This file exists only so the repo is a valid,
// runnable Next.js app for CI/deploy verification purposes.
export const metadata = {
  title: "Product B",
  description: "Phase 1 foundation scaffold — not a built product yet.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
