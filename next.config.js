/** @type {import('next').NextConfig} */
// Phase 1 scope only — no domain-specific configuration (no routing
// rewrites, no image domains, etc.) is added until the screens that need
// them are actually built, per Stage 6 §22's phase boundaries.
const nextConfig = {
  reactStrictMode: true,
};

module.exports = nextConfig;
