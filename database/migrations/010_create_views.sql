-- Migration 010: analytical views used by wf_completeness_check

\connect fruit_orchestrator

-- Line-level document coverage — used in completeness gate
CREATE OR REPLACE VIEW v_line_doc_coverage AS
SELECT
  ol.line_id,
  ol.case_id,
  ol.sku,
  ol.order_id,
  COUNT(cdl.doc_id) FILTER (
    WHERE pd.status = 'extracted'
      AND (pd.expiry_date IS NULL OR pd.expiry_date > CURRENT_DATE)
      AND de.label_ready = TRUE
  )::INT                     AS valid_label_ready_count,
  COUNT(cdl.doc_id) FILTER (
    WHERE pd.status IN ('expired', 'extraction_failed')
  )::INT                     AS invalid_count,
  ARRAY_AGG(cdl.doc_id)
    FILTER (WHERE pd.status = 'expired') AS expired_doc_ids
FROM order_lines ol
LEFT JOIN case_document_links cdl ON cdl.order_line_id = ol.line_id
LEFT JOIN product_docs pd         ON pd.doc_id = cdl.doc_id
LEFT JOIN document_entities de    ON de.doc_id = cdl.doc_id
GROUP BY ol.line_id, ol.case_id, ol.sku, ol.order_id;

-- Case-level readiness summary — quick status dashboard
CREATE OR REPLACE VIEW v_case_readiness AS
SELECT
  c.case_id,
  c.case_type,
  o.order_id,
  o.status                                               AS order_status,
  s.status                                               AS shipment_status,
  s.driver_name IS NOT NULL AND s.driver_name <> ''      AS has_driver,
  s.pallet_count IS NOT NULL AND s.pallet_count > 0      AS has_pallets,
  s.upd_id IS NOT NULL                                   AS has_upd,
  CARDINALITY(s.invoice_ids) > 0                         AS has_invoices,
  COALESCE(
    (SELECT bool_and(cov.valid_label_ready_count > 0)
     FROM v_line_doc_coverage cov
     WHERE cov.case_id = c.case_id), TRUE)               AS all_lines_covered,
  COALESCE(
    (SELECT NOT bool_or(pd.status = 'expired')
     FROM case_document_links cdl
     JOIN product_docs pd ON pd.doc_id = cdl.doc_id
     WHERE cdl.case_id = c.case_id), TRUE)               AS no_expired_docs
FROM cases c
LEFT JOIN orders    o ON o.case_id    = c.case_id
LEFT JOIN shipments s ON s.case_id    = c.case_id
WHERE c.case_type = 'order';
