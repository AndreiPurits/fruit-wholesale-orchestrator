-- Migration 008: case_document_links — explicit SKU-to-doc mapping
-- This is the join table that answers: "which product_doc covers this order_line?"
-- Sources: auto (by SKU match), auto (on new doc ingest), manual (Telegram command)

\connect fruit_orchestrator

CREATE TABLE IF NOT EXISTS case_document_links (
  id             UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id        UUID        NOT NULL REFERENCES cases(case_id),
  order_line_id  UUID        REFERENCES order_lines(line_id),
  doc_id         UUID        NOT NULL REFERENCES product_docs(doc_id),
  sku            TEXT        NOT NULL,
  link_type      TEXT        NOT NULL,  -- mirrors doc_type: 'phytosanitary_certificate' | etc.
  is_primary     BOOLEAN     NOT NULL DEFAULT FALSE,
  manual         BOOLEAN     NOT NULL DEFAULT FALSE,
  linked_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT uq_case_line_doc UNIQUE (case_id, order_line_id, doc_id)
);

CREATE INDEX IF NOT EXISTS idx_cdl_case_id       ON case_document_links(case_id);
CREATE INDEX IF NOT EXISTS idx_cdl_order_line_id ON case_document_links(order_line_id);
CREATE INDEX IF NOT EXISTS idx_cdl_doc_id        ON case_document_links(doc_id);
CREATE INDEX IF NOT EXISTS idx_cdl_sku           ON case_document_links(sku);

-- Views defined in 010_create_views.sql
