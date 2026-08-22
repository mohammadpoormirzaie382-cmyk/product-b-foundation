# curriculum

Curriculum -- knowledge graph (Track/Grade/Subject/.../ConceptPrerequisite). Implemented starting Phase 3 (Stage 6 S22). Owns the ConceptPrerequisite version-consistency application-layer check (see prisma/migrations/000_manual_check_constraints).

**Phase 1 boundary**: this module contains no domain logic yet. Per Stage 6
S22, Phase 1 ("Foundation") is scoped strictly to repo/CI/env config/database
schema -- implementing any business rule here before its assigned phase would
violate the build order's own dependency graph (e.g., Assessment cannot be
built before Identity + Curriculum exist, per Stage 6 S22 Phase 4's stated
prerequisites).
