# Architecture v2 — Design Reference

## Core principle: case_id

Every business process has one `case_id` (UUID). It is created once in `cases` and referenced by:

- `orders.case_id`
- `order_lines.case_id`
- `shipments.case_id`
- `manual_requests.case_id`
- `product_docs.case_id` (nullable for standalone docs)
- `case_document_links.case_id`
- `audit_log.case_id`
- `dead_letter_queue.case_id`

## Status domains

| Domain | Enum | Table |
|--------|------|-------|
| Order | `order_status` | `orders` |
| Document | `document_status` | `product_docs` |
| Shipment | `shipment_status` | `shipments` |

These enums are fully independent. No status from one domain appears in another table.

## Signature model

Telegram sends a notification containing a link to the EDI portal. The user signs on the portal. The portal calls:

```
POST /webhook/signature-callback/{case_id}
Body: { "signed_at": "...", "signer_name": "..." }
```

n8n resumes the Wait node in `wf_signature_confirmation`. Order status changes to `signed`.
Telegram plays no role in confirming the signature — only in notifying and reminding.

## Telegram layer split

| Workflow | Role |
|----------|------|
| `wf_tg_callback_router` | Routes `callbackQuery` events from inline keyboards |
| `wf_tg_message_router` | Routes text messages to open `manual_requests` |
| `wf_telegram_notify` | Fire-and-forget notifications (no Wait nodes) |
| `wf_telegram_manual_request` | Full lifecycle: send prompt → wait → validate → return value |

## SKU → product_docs mapping

`case_document_links` is the explicit join table. Three population sources:

1. **Auto at order_details** — on `wf_order_details_processing`, system JOINs `order_lines.sku` with `product_docs.product_sku` for valid/extracted docs
2. **Auto at doc ingest** — on `wf_product_docs_ingest`, system links new doc to all open cases with matching SKU
3. **Manual** — Telegram command `/link-doc {doc_id} {line_id}`, sets `manual=TRUE`

## Completeness gate

`wf_completeness_check` runs before `wf_final_shipment_bundle`. All six conditions must pass:

1. Order exists and is not failed/cancelled
2. `shipments.driver_name` is not null/empty
3. `shipments.pallet_count` is not null and > 0
4. `shipments.upd_id` is not null AND `invoice_ids` array is non-empty
5. Every `order_line` has at least one doc in `v_line_doc_coverage` with `valid_label_ready_count >= 1`
6. No `case_document_links` points to an expired `product_doc`

## Workflow topology

```
EDI webhook
    └─▶ wf_master_order
            ├─▶ wf_edi_order_intake
            ├─▶ wf_signature_confirmation  ◀── EDI portal callback (NOT Telegram)
            ├─▶ wf_order_details_processing
            │       ├─▶ wf_warehouse_notice
            │       ├─▶ wf_manual_driver_input  ──▶ wf_telegram_manual_request
            │       └─▶ wf_manual_pallet_input  ──▶ wf_telegram_manual_request
            ├─▶ wf_1c_preparation
            └─▶ wf_final_shipment_bundle
                    └─▶ wf_completeness_check (gate)

Doc upload webhook
    └─▶ wf_master_docs
            └─▶ wf_product_docs_ingest
                    └─▶ wf_entity_extraction
                            ├─▶ wf_doc_expiry_monitor
                            └─▶ wf_label_data_preparation

CRON 08:00
    └─▶ wf_doc_expiry_monitor

Telegram callbacks
    └─▶ wf_tg_callback_router ──▶ resume relevant workflow

Telegram messages
    └─▶ wf_tg_message_router ──▶ wf_telegram_manual_request (resume)

All workflows ──▶ wf_error_handler (via n8n Error Trigger)
```
