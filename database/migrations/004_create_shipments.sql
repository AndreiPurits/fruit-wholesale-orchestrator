-- Migration 004: shipments — one per order, tracks driver/pallets/1C artifacts

\connect fruit_orchestrator

CREATE TABLE IF NOT EXISTS shipments (
  shipment_id     UUID             PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id        TEXT             NOT NULL UNIQUE REFERENCES orders(order_id),
  case_id         UUID             NOT NULL REFERENCES cases(case_id),
  status          shipment_status  NOT NULL DEFAULT 'draft',
  driver_name     TEXT,
  pallet_count    INT              CHECK (pallet_count IS NULL OR pallet_count > 0),
  upd_id          TEXT,
  invoice_ids     TEXT[]           NOT NULL DEFAULT '{}',
  transport_data  JSONB            NOT NULL DEFAULT '{}',
  bundle_s3_path  TEXT,
  created_at      TIMESTAMPTZ      NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ      NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_shipments_case_id ON shipments(case_id);
CREATE INDEX IF NOT EXISTS idx_shipments_status  ON shipments(status);
