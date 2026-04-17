-- Migration 006: product_docs — commodity documents, independent of order flow
-- document_status enum only — no order_status values here

\connect fruit_orchestrator

CREATE TABLE IF NOT EXISTS product_docs (
  doc_id            UUID             PRIMARY KEY DEFAULT gen_random_uuid(),
  -- case_id is nullable: docs can exist before being linked to a case
  case_id           UUID             REFERENCES cases(case_id),
  product_sku       TEXT             NOT NULL,
  doc_type          TEXT             NOT NULL,  -- 'phytosanitary_certificate' | 'quality_cert' | 'permit' | 'other'
  source            TEXT,                        -- 'manual_upload' | 'api' | 'edi_attached'
  original_s3_path  TEXT,
  status            document_status  NOT NULL DEFAULT 'pending_extraction',
  expiry_date       DATE,
  expiry_status     TEXT             NOT NULL DEFAULT 'valid'
                                     CHECK (expiry_status IN ('valid', 'expiring_soon', 'expired')),
  uploaded_at       TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
  processed_at      TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_product_docs_sku       ON product_docs(product_sku);
CREATE INDEX IF NOT EXISTS idx_product_docs_status    ON product_docs(status);
CREATE INDEX IF NOT EXISTS idx_product_docs_case_id   ON product_docs(case_id);

-- Only index non-terminal docs for expiry monitor performance
CREATE INDEX IF NOT EXISTS idx_product_docs_expiry
  ON product_docs(expiry_date)
  WHERE status NOT IN ('expired', 'superseded');
