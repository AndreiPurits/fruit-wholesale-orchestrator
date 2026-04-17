-- Migration 001: Domain-specific status enums
-- Architecture v2: separate enums per domain, no shared mixed enum

\connect fruit_orchestrator

-- ─────────────────────────────────────────────
-- ORDER domain statuses
-- ─────────────────────────────────────────────
DO $$ BEGIN
  CREATE TYPE order_status AS ENUM (
    'waiting_for_signature',
    'signed',
    'waiting_for_order_details',
    'order_details_received',
    'sent_to_warehouse',
    'waiting_for_manual_data',
    'ready_for_1c',
    '1c_processing',
    'completed',
    'failed',
    'cancelled'
  );
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ─────────────────────────────────────────────
-- DOCUMENT domain statuses
-- ─────────────────────────────────────────────
DO $$ BEGIN
  CREATE TYPE document_status AS ENUM (
    'pending_extraction',
    'extracting',
    'extracted',
    'extraction_failed',
    'expiring_soon',
    'expired',
    'superseded'
  );
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ─────────────────────────────────────────────
-- SHIPMENT domain statuses
-- ─────────────────────────────────────────────
DO $$ BEGIN
  CREATE TYPE shipment_status AS ENUM (
    'draft',
    'waiting_for_driver',
    'waiting_for_pallets',
    'pending_1c',
    '1c_created',
    'ready',
    'dispatched',
    'failed'
  );
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;
