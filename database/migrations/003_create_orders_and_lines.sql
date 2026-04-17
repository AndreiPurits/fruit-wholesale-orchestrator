-- Migration 003: orders and order_lines

\connect fruit_orchestrator

CREATE TABLE IF NOT EXISTS orders (
  order_id                TEXT         PRIMARY KEY,
  case_id                 UUID         NOT NULL REFERENCES cases(case_id),
  network_id              TEXT         NOT NULL,
  status                  order_status NOT NULL DEFAULT 'waiting_for_signature',
  bid_reference           TEXT,
  edi_doc_url             TEXT,
  responsible_chat_id     TEXT,
  warehouse_chat_ids      TEXT[]       NOT NULL DEFAULT '{}',
  raw_edi_payload         JSONB        NOT NULL DEFAULT '{}',
  created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
  updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_orders_case_id   ON orders(case_id);
CREATE INDEX IF NOT EXISTS idx_orders_status    ON orders(status);
CREATE INDEX IF NOT EXISTS idx_orders_network   ON orders(network_id);

-- ─────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS order_lines (
  line_id       UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id      TEXT        NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
  case_id       UUID        NOT NULL REFERENCES cases(case_id),
  sku           TEXT        NOT NULL,
  product_name  TEXT        NOT NULL,
  quantity      NUMERIC     NOT NULL CHECK (quantity > 0),
  unit          TEXT        NOT NULL,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_order_lines_order_id ON order_lines(order_id);
CREATE INDEX IF NOT EXISTS idx_order_lines_case_id  ON order_lines(case_id);
CREATE INDEX IF NOT EXISTS idx_order_lines_sku      ON order_lines(sku);
