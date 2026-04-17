-- Migration 002: cases — primary business process identifier
-- case_id is the root anchor for all related entities in architecture v2

\connect fruit_orchestrator

CREATE TABLE IF NOT EXISTS cases (
  case_id                UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  case_type              TEXT        NOT NULL CHECK (case_type IN ('order', 'doc_only')),
  source                 TEXT        NOT NULL,  -- 'EDI' | 'manual' | 'api'
  n8n_wait_execution_id  TEXT,                  -- active Wait node execution_id
  last_error             TEXT,
  created_at             TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cases_type       ON cases(case_type);
CREATE INDEX IF NOT EXISTS idx_cases_created_at ON cases(created_at DESC);
