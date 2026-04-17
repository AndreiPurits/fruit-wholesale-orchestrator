-- Seed: minimal test case for local development and smoke testing

\connect fruit_orchestrator

-- Case
INSERT INTO cases (case_id, case_type, source)
VALUES ('00000000-0000-0000-0000-000000000001', 'order', 'EDI')
ON CONFLICT DO NOTHING;

-- Order
INSERT INTO orders (order_id, case_id, network_id, status, bid_reference, edi_doc_url, responsible_chat_id, warehouse_chat_ids)
VALUES (
  'EDI-TEST-001',
  '00000000-0000-0000-0000-000000000001',
  'METRO_RU',
  'waiting_for_signature',
  'CESSLINK-BID-TEST',
  'http://localhost:3999/sign/EDI-TEST-001',
  '123456789',
  ARRAY['111111111']
)
ON CONFLICT DO NOTHING;

-- Order lines
INSERT INTO order_lines (line_id, order_id, case_id, sku, product_name, quantity, unit)
VALUES
  ('00000000-0000-0000-0001-000000000001', 'EDI-TEST-001', '00000000-0000-0000-0000-000000000001', 'APPLE-GALA-KG',    'Яблоки Гала',     500, 'кг'),
  ('00000000-0000-0000-0001-000000000002', 'EDI-TEST-001', '00000000-0000-0000-0000-000000000001', 'GRAPE-MUSCAT-KG',  'Виноград Мускат', 200, 'кг'),
  ('00000000-0000-0000-0001-000000000003', 'EDI-TEST-001', '00000000-0000-0000-0000-000000000001', 'MANGO-KENT-KG',    'Манго Кент',       80, 'кг')
ON CONFLICT DO NOTHING;

-- Shipment stub
INSERT INTO shipments (order_id, case_id, status)
VALUES ('EDI-TEST-001', '00000000-0000-0000-0000-000000000001', 'draft')
ON CONFLICT DO NOTHING;

-- Test product doc (phytosanitary for APPLE-GALA-KG)
INSERT INTO product_docs (doc_id, product_sku, doc_type, source, status, expiry_date)
VALUES (
  '00000000-0000-0000-0002-000000000001',
  'APPLE-GALA-KG',
  'phytosanitary_certificate',
  'manual_upload',
  'extracted',
  CURRENT_DATE + INTERVAL '30 days'
)
ON CONFLICT DO NOTHING;

-- Document entities for test doc
INSERT INTO document_entities (doc_id, doc_number, product_name, product_type, declaration_date, expiry_date, issuing_authority, confidence_score, label_ready)
VALUES (
  '00000000-0000-0000-0002-000000000001',
  'ФС-77-TEST-00001',
  'Яблоки свежие сорт Гала',
  'Фрукты',
  CURRENT_DATE - INTERVAL '30 days',
  CURRENT_DATE + INTERVAL '30 days',
  'Россельхознадзор',
  0.97,
  FALSE
)
ON CONFLICT DO NOTHING;
