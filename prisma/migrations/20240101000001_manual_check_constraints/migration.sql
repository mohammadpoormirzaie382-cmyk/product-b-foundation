-- ============================================================================
-- Supplementary CHECK constraints — Stage 2.1 / Stage 2.1-patch requirements
-- that Prisma's declarative schema.prisma cannot express directly.
-- This file documents the constraints; it is applied as a raw-SQL migration
-- step after `prisma migrate dev`/`deploy` generates the base tables.
-- Nothing here introduces a new rule — every constraint below already exists
-- in the frozen Stage 2.1 specification (as patched in Stage 2.1's own
-- review pass). This file only makes it executable.
-- ============================================================================

-- Grade.level must stay within the product's defined range (Stage 2.1 §2.2)
ALTER TABLE grades
  ADD CONSTRAINT grade_level_range CHECK (level BETWEEN 10 AND 12);

-- ConceptPrerequisite must not self-reference (Stage 2.1 §2.2)
ALTER TABLE concept_prerequisites
  ADD CONSTRAINT concept_prerequisite_not_self CHECK (concept_id <> prerequisite_concept_id);

-- ObjectiveWeightProfile weights must sum to 1.00 (Stage 2.1 §2.3)
ALTER TABLE objective_weight_profiles
  ADD CONSTRAINT objective_weights_sum_to_one
  CHECK (final_exam_weight + konkur_weight = 1.00);

-- QuestionProvenance category/source/exam_year consistency
-- (Stage 2.1 §2.4, RELAXED per the Stage 2.1 patch, Change 8:
--  licensed_imported no longer requires exam_year — only verified_real does)
ALTER TABLE question_provenance
  ADD CONSTRAINT question_provenance_category_consistency
  CHECK (
    (category IN ('verified_real', 'licensed_imported') AND source_name IS NOT NULL)
    AND (category != 'verified_real' OR exam_year IS NOT NULL)
    OR
    (category IN ('ai_generated', 'user_created') AND source_name IS NULL AND exam_year IS NULL)
  );

-- MasteryEvidenceLog: duplicate attempt-driven evidence prevention
-- (Stage 2.1 patch, Finding F6) — a PARTIAL unique index so admin-correction
-- rows (question_attempt_id IS NULL) remain unrestricted, per the patch's
-- explicit instruction not to block legitimate multiple corrections.
CREATE UNIQUE INDEX mastery_evidence_log_attempt_dimension_unique
  ON mastery_evidence_log (question_attempt_id, dimension)
  WHERE question_attempt_id IS NOT NULL;

-- NOTE: the following invariants are documented here for completeness but are
-- NOT expressed as database constraints — they are application-layer rules
-- by deliberate architectural decision (Stage 2.1 §12/§25, Stage 6 §9/§12),
-- because Postgres cannot cheaply express a cross-row equality check between
-- a table and its foreign key's foreign key without a trigger, and a trigger
-- was judged unnecessary complexity for this stage:
--   1. ConceptPrerequisite.conceptId.curriculumVersionId must equal
--      ConceptPrerequisite.prerequisiteConceptId.curriculumVersionId
--   2. QuestionAttempt.studentId must equal its AssessmentSession.studentId
-- Both MUST be validated in the application/domain layer before the relevant
-- write is committed. See src/domains/curriculum and src/domains/assessment
-- for where these checks belong once Phase 3/4 (Stage 6 §22) implement them.
