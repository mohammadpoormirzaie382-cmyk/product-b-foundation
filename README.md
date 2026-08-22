# Product B — Phase 1 (Foundation) Scaffold

This repository implements **exactly Phase 1** of the build order frozen in
Stage 6 §22, as authorized by Stage 7's handoff and Stage 8's determination
that Phase 1 is the correct, disciplined first implementation slice —
nothing more.

## What Phase 1 is

> "Foundation: repo, CI, hosting, env config, database schema applied.
> Testable: nothing user-facing yet. Must not yet build: any domain logic."
> — Stage 6 §22

Concretely, this repo contains:

- A Prisma schema (`prisma/schema.prisma`) that is a direct, field-for-field
  translation of the **frozen Stage 2.1 database schema** (as patched by
  Stage 2.1's own adversarial-review pass, plus the single Stage 7 addition:
  `RecommendationLog.scoringConfigVersion`). No entity, relationship, or
  business rule was invented here — every model, enum, and comment traces to
  a specific prior-stage decision, cited inline.
- A supplementary raw-SQL migration (`prisma/migrations/000_manual_check_constraints/migration.sql`)
  for the CHECK constraints and partial unique index Prisma's declarative
  schema can't express — each one cited back to the finding that required it.
- A minimal, runnable Next.js + TypeScript app shell — **not** any Stage 3
  screen. It exists only so CI and deployment can be verified against a real
  build, per Stage 6 §22's "repo, CI, hosting" scope.
- CI (`.github/workflows/ci.yml`) running install/typecheck/lint/schema
  validation — the only checks meaningful before any domain logic exists.
- Thirteen empty domain module directories under `src/domains/`, one per
  Stage 6 §3's domain list, each with a README stating exactly which future
  phase implements it and why — so the repository's structure itself
  reflects the frozen build order, without pre-building anything out of turn.

## What Phase 1 explicitly does NOT contain

- No business/domain logic (Decision module, Explanation module, etc.) —
  starts Phase 4/5/6 (Stage 6 §22).
- No API routes / server actions.
- No Stage 3 screens (Today, Plan, Practice, Progress, You) or any Stage 4/5
  visual design system implementation.
- No authentication implementation (config is templated in `.env.example`;
  the actual auth flow is Phase 2).
- No seed data (Grade 10 Math/Physics content seeding is a Phase 3
  deliverable, per Stage 2.1 §32 / Stage 6 §22).
- No test suite beyond schema/type/lint validation — the full testing
  blueprint (Stage 6 §21) applies once there is domain logic to test.

## A note on this environment

`prisma validate` and `npm install` could not be executed in the environment
that produced this scaffold (no network access to fetch packages) — the
schema was hand-verified against the frozen Stage 2.1/2.1-patch specification
instead. Running `npm install && npm run prisma:validate` should be the first
step taken in a networked environment before Phase 2 begins, to confirm the
schema compiles cleanly.

## Next step

Phase 2 (Identity / Onboarding) per Stage 6 §22 — not started here.
