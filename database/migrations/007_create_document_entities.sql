-- Migration 007: document_entities — extracted fields from product docs + sticker payload

\connect fruit_orchestrator

CREATE TABLE IF NOT EXISTS document_entities (
  entity_id          UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
  doc_id             UUID         NOT NULL UNIQUE REFERENCES product_docs(doc_id) ON DELETE CASCADE,
  doc_number         TEXT,
  permit_number      TEXT,
  product_name       TEXT,
  product_type       TEXT,
  declaration_date   DATE,
  expiry_date        DATE,
  issuing_authority  TEXT,
  confidence_score   NUMERIC(4,3) CHECK (confidence_score BETWEEN 0 AND 1),
  -- sticker_payload and ZPL path populated by wf_label_data_preparation
  sticker_payload    JSONB,
  sticker_s3_path    TEXT,
  label_ready        BOOLEAN      NOT NULL DEFAULT FALSE,
  extracted_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_document_entities_doc_id      ON document_entities(doc_id);
CREATE INDEX IF NOT EXISTS idx_document_entities_label_ready ON document_entities(label_ready) WHERE label_ready = FALSE;
