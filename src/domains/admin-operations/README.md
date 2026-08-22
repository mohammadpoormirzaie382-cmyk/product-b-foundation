# admin-operations

Admin / Operations -- content/config management, moderation, audit. Can be built in parallel with the student-facing track throughout (Stage 5 S12 / Stage 6 S22).

**Phase 1 boundary**: this module contains no domain logic yet. Per Stage 6
S22, Phase 1 ("Foundation") is scoped strictly to repo/CI/env config/database
schema -- implementing any business rule here before its assigned phase would
violate the build order's own dependency graph (e.g., Assessment cannot be
built before Identity + Curriculum exist, per Stage 6 S22 Phase 4's stated
prerequisites).
