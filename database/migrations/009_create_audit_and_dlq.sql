-- Migration 009: audit_log and dead_letter_queue

\connect fruit_orchestrator

-- ─────────────────────────────────────────────
-- Audit log — immutable append-only event trail
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS audit_log (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id     UUID        REFERENCES cases(case_id),
  order_id    TEXT,
  doc_id      UUID,
  workflow    TEXT        NOT NULL,
  event       TEXT        NOT NULL,
  -- actor format: 'system' | 'telegram:<chat_id>' | 'edi' | 'admin'
  actor       TEXT        NOT NULL DEFAULT 'system',
  payload     JSONB       NOT NULL DEFAULT '{}',
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_case_id    ON audit_log(case_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_order_id   ON audit_log(order_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_doc_id     ON audit_log(doc_id,   created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_workflow   ON audit_log(workflow,  created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_event      ON audit_log(event);

-- ─────────────────────────────────────────────
-- Dead letter queue
-- ─────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS dead_letter_queue (
  id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id        UUID        REFERENCES cases(case_id),
  workflow       TEXT        NOT NULL,
  error_type     TEXT        NOT NULL,
  payload        JSONB       NOT NULL,
  error          TEXT,
  retry_count    INT         NOT NULL DEFAULT 0,
  next_retry_at  TIMESTAMPTZ,
  resolved       BOOLEAN     NOT NULL DEFAULT FALSE,
  resolved_at    TIMESTAMPTZ,
  -- resolver: 'system' | 'admin:<chat_id>'
  resolved_by    TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_dlq_unresolved
  ON dead_letter_queue(next_retry_at)
  WHERE resolved = FALSE;

CREATE INDEX IF NOT EXISTS idx_dlq_case_id ON dead_letter_queue(case_id);
