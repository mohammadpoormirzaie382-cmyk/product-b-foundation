-- ============================================================================
-- Migration 20240101000000_init
-- Baseline schema for Product B — hand-authored translation of
-- prisma/schema.prisma (the frozen Stage 2.1 data architecture, as patched,
-- plus the single Stage 7 addition). This is migration 1 of 2 in the
-- deterministic chain:
--   1. 20240101000000_init                      (this file — creates all tables)
--   2. 20240101000001_manual_check_constraints   (adds CHECK/index constraints
--                                                  that reference these tables)
--
-- PROVENANCE / VERIFICATION NOTE (read before trusting this file):
-- This migration was authored by hand, table-by-table against
-- prisma/schema.prisma, because the sandboxed environment that produced it
-- has no network egress (no npm registry access) and therefore could not
-- install the Prisma CLI or run `prisma migrate dev` / `prisma migrate diff`
-- against a live or shadow database to auto-generate this file. It has NOT
-- been executed against a real Postgres instance. Before this migration is
-- trusted as authoritative, it must be verified in a networked environment by
-- either (a) running `prisma migrate diff --from-empty
-- --to-schema-datamodel prisma/schema.prisma --script` and confirming it
-- matches this file, or (b) applying it to a throwaway database with
-- `prisma migrate deploy` and confirming `prisma migrate status` reports no
-- drift against schema.prisma. This is reported as an open verification step
-- in the Stage 8.1 report, not silently assumed to be correct.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
CREATE TYPE "UserRole" AS ENUM ('student', 'admin');
CREATE TYPE "ConsentType" AS ENUM ('terms', 'data_processing', 'wellbeing_signal_opt_in');
CREATE TYPE "RequestStatus" AS ENUM ('pending', 'processing', 'completed', 'failed');
CREATE TYPE "CognitiveType" AS ENUM ('recall', 'conceptual', 'procedural', 'mixed');
CREATE TYPE "ObjectiveWeightSource" AS ENUM ('self_reported', 'grade_default');
CREATE TYPE "ExamType" AS ENUM ('final', 'konkur', 'school_test');
CREATE TYPE "QuestionType" AS ENUM ('mcq', 'descriptive', 'numeric');
CREATE TYPE "CognitiveDemand" AS ENUM ('recall', 'application', 'multi_step', 'analysis');
CREATE TYPE "ProvenanceCategory" AS ENUM ('verified_real', 'licensed_imported', 'ai_generated', 'user_created');
CREATE TYPE "VerificationStatus" AS ENUM ('unverified', 'reviewed', 'verified');
CREATE TYPE "ExamRelevanceTag" AS ENUM ('final_exam_relevant', 'konkur_relevant', 'both');
CREATE TYPE "MasteryStateLevel" AS ENUM ('unknown', 'emerging', 'fragile', 'developing', 'functional', 'strong', 'mastered');
CREATE TYPE "EstimateConfidence" AS ENUM ('very_low', 'low', 'moderate', 'high', 'very_high');
CREATE TYPE "MasteryDimension" AS ENUM ('recall', 'conceptual', 'procedural', 'accuracy', 'speed', 'retention_risk');
CREATE TYPE "WellbeingSignalType" AS ENUM ('fatigue', 'high_workload', 'low_concentration', 'stress');
CREATE TYPE "SessionType" AS ENUM ('diagnostic', 'practice', 'exam_simulation', 'revision');
CREATE TYPE "GradedBy" AS ENUM ('auto', 'ai_assisted', 'admin');
CREATE TYPE "MistakeCategory" AS ENUM ('knowledge_gap', 'conceptual', 'prerequisite_weakness', 'calculation_error', 'careless', 'misreading', 'weak_recall', 'poor_strategy', 'time_pressure', 'guessing', 'overconfidence', 'underconfidence', 'uncertain');
CREATE TYPE "ClassificationConfidence" AS ENUM ('low', 'moderate', 'high');
CREATE TYPE "ClassifiedBy" AS ENUM ('deterministic', 'llm_assisted');
CREATE TYPE "PlanMode" AS ENUM ('normal', 'emergency_exam');
CREATE TYPE "TaskType" AS ENUM ('learn', 'review', 'practice', 'mini_test', 'revision', 'rest');
CREATE TYPE "TaskStatus" AS ENUM ('pending', 'completed', 'missed');
CREATE TYPE "EntitlementStatus" AS ENUM ('trial', 'active', 'expired');
CREATE TYPE "ContentReviewItemType" AS ENUM ('question', 'canonical_method');
CREATE TYPE "ContentReviewStatus" AS ENUM ('pending', 'approved', 'rejected');

-- ---------------------------------------------------------------------------
-- Identity & Consent
-- ---------------------------------------------------------------------------
CREATE TABLE "users" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "role" "UserRole" NOT NULL,
  "email" TEXT UNIQUE,
  "phone" TEXT UNIQUE,
  "password_hash" TEXT,
  "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "deleted_at" TIMESTAMPTZ,
  "is_deleted" BOOLEAN NOT NULL DEFAULT false
);

CREATE TABLE "tracks" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "name" TEXT NOT NULL UNIQUE
);

CREATE TABLE "grades" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "level" INTEGER NOT NULL UNIQUE
);

CREATE TABLE "student_profiles" (
  "user_id" TEXT PRIMARY KEY REFERENCES "users"("id"),
  "display_name" TEXT NOT NULL,
  "grade_id" TEXT NOT NULL REFERENCES "grades"("id"),
  "track_id" TEXT NOT NULL REFERENCES "tracks"("id"),
  "academic_year" TEXT NOT NULL,
  "subjects" TEXT[] NOT NULL DEFAULT '{}',
  "onboarding_completed_at" TIMESTAMPTZ,
  "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX "student_profiles_grade_id_track_id_idx" ON "student_profiles" ("grade_id", "track_id");

CREATE TABLE "guardian_links" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "guardian_contact" TEXT NOT NULL,
  "relationship" TEXT,
  "verified_at" TIMESTAMPTZ
);

CREATE TABLE "consent_records" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "user_id" TEXT NOT NULL REFERENCES "users"("id"),
  "consent_type" "ConsentType" NOT NULL,
  "granted" BOOLEAN NOT NULL,
  "recorded_at" TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX "consent_records_user_id_consent_type_idx" ON "consent_records" ("user_id", "consent_type");

CREATE TABLE "data_export_requests" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "user_id" TEXT NOT NULL REFERENCES "users"("id"),
  "status" "RequestStatus" NOT NULL DEFAULT 'pending',
  "requested_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "completed_at" TIMESTAMPTZ
);

CREATE TABLE "data_deletion_requests" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "user_id" TEXT NOT NULL REFERENCES "users"("id"),
  "status" "RequestStatus" NOT NULL DEFAULT 'pending',
  "requested_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "completed_at" TIMESTAMPTZ
);

-- ---------------------------------------------------------------------------
-- Curriculum Graph
-- ---------------------------------------------------------------------------
CREATE TABLE "curriculum_versions" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "label" TEXT NOT NULL,
  "effective_from" TIMESTAMPTZ NOT NULL,
  "superseded_by" TEXT REFERENCES "curriculum_versions"("id")
);

CREATE TABLE "subjects" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "name" TEXT NOT NULL,
  "track_id" TEXT NOT NULL REFERENCES "tracks"("id"),
  "grade_id" TEXT NOT NULL REFERENCES "grades"("id"),
  UNIQUE ("name", "track_id", "grade_id")
);

CREATE TABLE "textbooks" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "subject_id" TEXT NOT NULL REFERENCES "subjects"("id"),
  "title" TEXT NOT NULL,
  "curriculum_version_id" TEXT NOT NULL REFERENCES "curriculum_versions"("id")
);

CREATE TABLE "chapters" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "textbook_id" TEXT NOT NULL REFERENCES "textbooks"("id"),
  "order_index" INTEGER NOT NULL,
  "title" TEXT NOT NULL,
  UNIQUE ("textbook_id", "order_index")
);

CREATE TABLE "topics" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "chapter_id" TEXT NOT NULL REFERENCES "chapters"("id"),
  "title" TEXT NOT NULL,
  "order_index" INTEGER NOT NULL
);

CREATE TABLE "concepts" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "topic_id" TEXT NOT NULL REFERENCES "topics"("id"),
  "title" TEXT NOT NULL,
  "importance_weight" DECIMAL(3,2) NOT NULL DEFAULT 0.50,
  "cognitive_type" "CognitiveType" NOT NULL,
  "curriculum_version_id" TEXT NOT NULL REFERENCES "curriculum_versions"("id")
);
CREATE INDEX "concepts_topic_id_idx" ON "concepts" ("topic_id");

CREATE TABLE "concept_prerequisites" (
  "concept_id" TEXT NOT NULL REFERENCES "concepts"("id"),
  "prerequisite_concept_id" TEXT NOT NULL REFERENCES "concepts"("id"),
  PRIMARY KEY ("concept_id", "prerequisite_concept_id")
);

-- ---------------------------------------------------------------------------
-- Objective Model
-- ---------------------------------------------------------------------------
CREATE TABLE "objective_weight_profiles" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "final_exam_weight" DECIMAL(3,2) NOT NULL,
  "konkur_weight" DECIMAL(3,2) NOT NULL,
  "source" "ObjectiveWeightSource" NOT NULL DEFAULT 'grade_default',
  "effective_from" TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE "exam_events" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "exam_type" "ExamType" NOT NULL,
  "subject_id" TEXT REFERENCES "subjects"("id"),
  "date" DATE NOT NULL
);
CREATE INDEX "exam_events_student_id_date_idx" ON "exam_events" ("student_id", "date");

-- ---------------------------------------------------------------------------
-- Content
-- ---------------------------------------------------------------------------
CREATE TABLE "questions" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "concept_id" TEXT NOT NULL REFERENCES "concepts"("id"),
  "question_type" "QuestionType" NOT NULL,
  "cognitive_demand" "CognitiveDemand" NOT NULL,
  "calibrated_difficulty" DECIMAL(4,3) NOT NULL DEFAULT 0.500,
  "estimated_time_seconds" INTEGER NOT NULL,
  "body" TEXT NOT NULL,
  "answer_key" TEXT NOT NULL,
  "created_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "is_active" BOOLEAN NOT NULL DEFAULT true
);
CREATE INDEX "questions_concept_id_calibrated_difficulty_idx" ON "questions" ("concept_id", "calibrated_difficulty");

CREATE TABLE "question_provenance" (
  "question_id" TEXT PRIMARY KEY REFERENCES "questions"("id"),
  "category" "ProvenanceCategory" NOT NULL,
  "source_name" TEXT,
  "exam_year" INTEGER,
  "reference_id" TEXT,
  "licensing_status" TEXT,
  "verification_status" "VerificationStatus" NOT NULL DEFAULT 'unverified'
);

CREATE TABLE "question_tags" (
  "question_id" TEXT NOT NULL REFERENCES "questions"("id"),
  "tag" "ExamRelevanceTag" NOT NULL,
  PRIMARY KEY ("question_id", "tag")
);

CREATE TABLE "canonical_methods" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "concept_id" TEXT NOT NULL UNIQUE REFERENCES "concepts"("id"),
  "standard_method" TEXT NOT NULL,
  "required_formulas" TEXT[],
  "reasoning_pattern" TEXT NOT NULL,
  "common_mistakes" TEXT[],
  "verification_status" "VerificationStatus" NOT NULL DEFAULT 'unverified',
  "reviewed_by" TEXT,
  "reviewed_at" TIMESTAMPTZ
);

CREATE TABLE "canonical_method_alternatives" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "canonical_method_id" TEXT NOT NULL REFERENCES "canonical_methods"("id"),
  "description" TEXT NOT NULL,
  "is_discouraged" BOOLEAN NOT NULL DEFAULT false
);

-- ---------------------------------------------------------------------------
-- Student Intelligence / State
-- ---------------------------------------------------------------------------
CREATE TABLE "mastery_states" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "concept_id" TEXT NOT NULL REFERENCES "concepts"("id"),
  "exposure_count" INTEGER NOT NULL DEFAULT 0,
  "recall_score" DECIMAL(4,3) NOT NULL DEFAULT 0,
  "conceptual_score" DECIMAL(4,3) NOT NULL DEFAULT 0,
  "procedural_score" DECIMAL(4,3) NOT NULL DEFAULT 0,
  "accuracy" DECIMAL(4,3) NOT NULL DEFAULT 0,
  "speed_percentile" DECIMAL(4,3),
  "confidence_gap" DECIMAL(4,3),
  "retention_risk" DECIMAL(4,3) NOT NULL DEFAULT 1.0,
  "mastery_state" "MasteryStateLevel" NOT NULL DEFAULT 'unknown',
  "estimate_confidence" "EstimateConfidence" NOT NULL DEFAULT 'very_low',
  "last_evidence_at" TIMESTAMPTZ,
  "updated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "version" INTEGER NOT NULL DEFAULT 1,
  UNIQUE ("student_id", "concept_id")
);
CREATE INDEX "mastery_states_student_id_mastery_state_idx" ON "mastery_states" ("student_id", "mastery_state");
CREATE INDEX "mastery_states_concept_id_retention_risk_idx" ON "mastery_states" ("concept_id", "retention_risk");

CREATE TABLE "assessment_sessions" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "session_type" "SessionType" NOT NULL,
  "started_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "completed_at" TIMESTAMPTZ
);
CREATE INDEX "assessment_sessions_student_id_session_type_started_at_idx" ON "assessment_sessions" ("student_id", "session_type", "started_at");

CREATE TABLE "question_attempts" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "session_id" TEXT NOT NULL REFERENCES "assessment_sessions"("id"),
  "question_id" TEXT NOT NULL REFERENCES "questions"("id"),
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "response" TEXT NOT NULL,
  "is_correct" BOOLEAN,
  "response_time_ms" INTEGER NOT NULL,
  "submitted_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "graded_by" "GradedBy",
  "graded_at" TIMESTAMPTZ
);
CREATE INDEX "question_attempts_student_id_question_id_submitted_at_idx" ON "question_attempts" ("student_id", "question_id", "submitted_at");
CREATE INDEX "question_attempts_session_id_idx" ON "question_attempts" ("session_id");

CREATE TABLE "mastery_evidence_log" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "mastery_state_id" TEXT NOT NULL REFERENCES "mastery_states"("id"),
  "question_attempt_id" TEXT REFERENCES "question_attempts"("id"),
  "dimension" "MasteryDimension" NOT NULL,
  "delta" DECIMAL(5,3) NOT NULL,
  "resulting_value" DECIMAL(4,3) NOT NULL,
  "recorded_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "actor_id" TEXT REFERENCES "users"("id")
);
CREATE INDEX "mastery_evidence_log_mastery_state_id_recorded_at_idx" ON "mastery_evidence_log" ("mastery_state_id", "recorded_at");

CREATE TABLE "confidence_self_reports" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "concept_id" TEXT NOT NULL REFERENCES "concepts"("id"),
  "self_rating" DECIMAL(4,3) NOT NULL,
  "recorded_at" TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX "confidence_self_reports_student_id_concept_id_recorded_at_idx" ON "confidence_self_reports" ("student_id", "concept_id", "recorded_at");

CREATE TABLE "behavior_snapshots" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "window_start" DATE NOT NULL,
  "window_end" DATE NOT NULL,
  "completion_rate" DECIMAL(4,3) NOT NULL,
  "consistency_score" DECIMAL(4,3) NOT NULL,
  UNIQUE ("student_id", "window_start", "window_end")
);

CREATE TABLE "wellbeing_signals" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "signal" "WellbeingSignalType" NOT NULL,
  "recorded_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "expires_at" TIMESTAMPTZ NOT NULL
);

-- ---------------------------------------------------------------------------
-- Mistake
-- ---------------------------------------------------------------------------
CREATE TABLE "mistakes" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "question_attempt_id" TEXT NOT NULL UNIQUE REFERENCES "question_attempts"("id"),
  "category" "MistakeCategory" NOT NULL,
  "classification_confidence" "ClassificationConfidence" NOT NULL,
  "root_cause_concept_id" TEXT REFERENCES "concepts"("id"),
  "classified_by" "ClassifiedBy" NOT NULL,
  "classified_at" TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- Decision Layer
-- ---------------------------------------------------------------------------
CREATE TABLE "recommendation_logs" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "generated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "top_action_type" TEXT NOT NULL,
  "target_concept_id" TEXT REFERENCES "concepts"("id"),
  "score_breakdown" JSONB NOT NULL,
  "explanation_text" TEXT NOT NULL,
  "objective_weight_profile_id" TEXT NOT NULL REFERENCES "objective_weight_profiles"("id"),
  "scoring_config_version" TEXT
);
CREATE INDEX "recommendation_logs_student_id_generated_at_idx" ON "recommendation_logs" ("student_id", "generated_at");

CREATE TABLE "study_plans" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "plan_date" DATE NOT NULL,
  "mode" "PlanMode" NOT NULL DEFAULT 'normal',
  "generated_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE ("student_id", "plan_date")
);

CREATE TABLE "tasks" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "study_plan_id" TEXT NOT NULL REFERENCES "study_plans"("id"),
  "recommendation_log_id" TEXT REFERENCES "recommendation_logs"("id"),
  "concept_id" TEXT REFERENCES "concepts"("id"),
  "task_type" "TaskType" NOT NULL,
  "estimated_minutes" INTEGER NOT NULL,
  "status" "TaskStatus" NOT NULL DEFAULT 'pending',
  "completed_at" TIMESTAMPTZ
);
CREATE INDEX "tasks_study_plan_id_status_idx" ON "tasks" ("study_plan_id", "status");

-- question_attempts.task association (Task <-> QuestionAttempt is 1-to-many
-- from Task in schema.prisma via an implicit relation; modeled here as a
-- nullable FK column on question_attempts pointing back to tasks)
ALTER TABLE "question_attempts" ADD COLUMN "task_id" TEXT REFERENCES "tasks"("id");

CREATE TABLE "revision_queue_items" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "concept_id" TEXT NOT NULL REFERENCES "concepts"("id"),
  "priority_score" DECIMAL(5,3) NOT NULL,
  "due_at" TIMESTAMPTZ NOT NULL,
  "resolved_at" TIMESTAMPTZ,
  UNIQUE ("student_id", "concept_id", "due_at")
);
CREATE INDEX "revision_queue_items_student_id_due_at_idx" ON "revision_queue_items" ("student_id", "due_at");

-- ---------------------------------------------------------------------------
-- Analytics
-- ---------------------------------------------------------------------------
CREATE TABLE "performance_snapshots" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "period_start" DATE NOT NULL,
  "period_end" DATE NOT NULL,
  "subject_id" TEXT REFERENCES "subjects"("id"),
  "metrics" JSONB NOT NULL,
  UNIQUE ("student_id", "period_start", "period_end", "subject_id")
);

-- ---------------------------------------------------------------------------
-- Notification
-- ---------------------------------------------------------------------------
CREATE TABLE "notification_rules" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "trigger_type" TEXT NOT NULL,
  "is_active" BOOLEAN NOT NULL DEFAULT true,
  "max_per_day" INTEGER NOT NULL DEFAULT 3
);

CREATE TABLE "notification_logs" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "rule_id" TEXT NOT NULL REFERENCES "notification_rules"("id"),
  "sent_at" TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX "notification_logs_student_id_sent_at_idx" ON "notification_logs" ("student_id", "sent_at");

-- ---------------------------------------------------------------------------
-- Entitlement
-- ---------------------------------------------------------------------------
CREATE TABLE "plans" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "name" TEXT NOT NULL UNIQUE,
  "features" JSONB NOT NULL,
  "limits" JSONB NOT NULL
);

CREATE TABLE "entitlements" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL UNIQUE REFERENCES "student_profiles"("user_id"),
  "plan_id" TEXT NOT NULL REFERENCES "plans"("id"),
  "trial_start" DATE,
  "trial_end" DATE,
  "status" "EntitlementStatus" NOT NULL
);

CREATE TABLE "usage_counters" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "student_id" TEXT NOT NULL REFERENCES "student_profiles"("user_id"),
  "feature" TEXT NOT NULL,
  "period" DATE NOT NULL,
  "count" INTEGER NOT NULL DEFAULT 0,
  UNIQUE ("student_id", "feature", "period")
);

-- ---------------------------------------------------------------------------
-- Admin / Ops
-- ---------------------------------------------------------------------------
CREATE TABLE "admin_users" (
  "id" TEXT PRIMARY KEY REFERENCES "users"("id"),
  "permissions" TEXT[] NOT NULL DEFAULT '{}'
);

ALTER TABLE "canonical_methods" ADD CONSTRAINT "canonical_methods_reviewed_by_fkey"
  FOREIGN KEY ("reviewed_by") REFERENCES "admin_users"("id");

CREATE TABLE "audit_logs" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "actor_id" TEXT NOT NULL REFERENCES "users"("id"),
  "action" TEXT NOT NULL,
  "target_table" TEXT NOT NULL,
  "target_id" TEXT NOT NULL,
  "occurred_at" TIMESTAMPTZ NOT NULL DEFAULT now(),
  "before_state" JSONB,
  "after_state" JSONB
);
CREATE INDEX "audit_logs_target_table_target_id_idx" ON "audit_logs" ("target_table", "target_id");

CREATE TABLE "content_review_items" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "item_type" "ContentReviewItemType" NOT NULL,
  "item_id" TEXT NOT NULL,
  "status" "ContentReviewStatus" NOT NULL DEFAULT 'pending',
  "reviewed_by" TEXT REFERENCES "admin_users"("id")
);

CREATE TABLE "feature_flags" (
  "id" TEXT PRIMARY KEY DEFAULT gen_random_uuid()::text,
  "key" TEXT NOT NULL UNIQUE,
  "enabled" BOOLEAN NOT NULL DEFAULT false
);
