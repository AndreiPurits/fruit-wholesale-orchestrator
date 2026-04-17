-- Migration 005: manual_requests — Telegram human-in-the-loop input tracking

\connect fruit_orchestrator

CREATE TABLE IF NOT EXISTS manual_requests (
  request_id      UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  case_id         UUID        NOT NULL REFERENCES cases(case_id),
  order_id        TEXT        REFERENCES orders(order_id),
  input_type      TEXT        NOT NULL
                              CHECK (input_type IN (
                                'driver_name',
                                'pallet_count',
                                'warehouse_confirm'
                              )),
  status          TEXT        NOT NULL DEFAULT 'pending'
                              CHECK (status IN (
                                'pending',
                                'completed',
                                'expired',
                                'cancelled'
                              )),
  chat_id         TEXT        NOT NULL,
  tg_message_id   BIGINT,
  value           TEXT,
  -- n8n Wait node resume URL — stored so DLQ retry can re-trigger
  n8n_resume_url  TEXT,
  expires_at      TIMESTAMPTZ,
  reminder_sent   BOOLEAN     NOT NULL DEFAULT FALSE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at    TIMESTAMPTZ
);

-- Fast lookup: find open request for a given chat
CREATE INDEX IF NOT EXISTS idx_manual_requests_chat_pending
  ON manual_requests(chat_id, status)
  WHERE status = 'pending';

CREATE INDEX IF NOT EXISTS idx_manual_requests_case_id
  ON manual_requests(case_id);

CREATE INDEX IF NOT EXISTS idx_manual_requests_expires
  ON manual_requests(expires_at)
  WHERE status = 'pending';
