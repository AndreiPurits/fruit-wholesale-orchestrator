-- Migration 012: Architecture v3 additions
-- Adds: bidding order_status, sent_to_1c order_status,
--       onec_order_id column on shipments,
--       mandatory_doc_requirements table for network+SKU doc rules

\connect fruit_orchestrator

-- Add new order_status values (idempotent via IF NOT EXISTS)
ALTER TYPE order_status ADD VALUE IF NOT EXISTS 'bidding'     BEFORE 'waiting_for_signature';
ALTER TYPE order_status ADD VALUE IF NOT EXISTS 'sent_to_1c' AFTER  'signed';

-- Add 1C order reference column to shipments
ALTER TABLE shipments ADD COLUMN IF NOT EXISTS onec_order_id TEXT;

-- Mandatory document requirements per trading-network + SKU
CREATE TABLE IF NOT EXISTS mandatory_doc_requirements (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  network_id  TEXT        NOT NULL,
  sku         TEXT        NOT NULL,
  doc_type    TEXT        NOT NULL,   -- 'phytosanitary_certificate' | 'quality_cert' | 'permit' | 'other'
  is_required BOOLEAN     NOT NULL DEFAULT TRUE,
  notes       TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_mdr_network_sku_doctype UNIQUE (network_id, sku, doc_type)
);

CREATE INDEX IF NOT EXISTS idx_mdr_network_id ON mandatory_doc_requirements(network_id);
CREATE INDEX IF NOT EXISTS idx_mdr_sku        ON mandatory_doc_requirements(sku);
