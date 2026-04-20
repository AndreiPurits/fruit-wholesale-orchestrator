# Architecture v3 — Design Reference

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

### order_status values (v3)

```
bidding → waiting_for_signature → signed → sent_to_1c → order_details_received
    → sent_to_warehouse → waiting_for_manual_data → ready_for_1c
    → 1c_processing → completed
                                                    └── failed | cancelled (any step)
```

## Process flow

### 1. Торги (bidding phase)

EDI sends the initial order. The system creates a `case` and an `order` with status `bidding`. An HTTP call is made to the EDI API to **auto-confirm any counter-party changes** (status transitions to `waiting_for_signature`).

### 2. Signature (EDI authority only)

Telegram sends a notification containing a link to the EDI portal (`signature_required` message). The user signs on the portal. The portal calls:

```
POST /webhook/signature-callback/{case_id}
Body: { "signed_at": "...", "signer_name": "..." }
```

n8n resumes the Wait node in `wf_signature_confirmation`. Order status changes to `signed`.
**Telegram plays no role in confirming the signature — only in notifying and reminding.**

### 3. Signed version → 1C (immediate)

Immediately after signature confirmation, `wf_signature_confirmation` calls:
```
POST {ONEC_API_BASE_URL}/orders
```
The returned `onec_order_id` is saved to `shipments.onec_order_id`. Order status changes to `sent_to_1c`.

### 4. Warehouse notice (no prices)

When EDI sends order details (`order_details_received` event), `wf_order_details_processing`:
1. Inserts order lines
2. Auto-links existing product docs by SKU
3. Calls `wf_warehouse_notice` → sends table to warehouse Telegram chats (product name + quantity + unit, **no prices**)

### 5. Mandatory document check

Immediately after `wf_warehouse_notice` completes, `wf_mandatory_doc_check` is triggered in parallel. It queries `mandatory_doc_requirements` for the current `network_id` and verifies that each required document type is covered. Missing docs trigger a Telegram alert to the responsible person.

### 6. Google Sheets registry (Реестр УПД и транспорт AXM)

`wf_gsheet_registry_update` appends a new row to the Google Sheet `GSHEET_REGISTRY_SHEET` with:
- Дата (current date)
- Торговая сеть (network_id)
- Заказ (order_id)
- case_id
- УПД (upd_id if available, otherwise "ожидание")
- Накладные (invoice_ids joined)
- Водитель ("ожидание" until collected)
- Паллеты ("ожидание" until collected)
- 1С заказ (onec_order_id)
- Статус / Примечания

### 7. Driver name + pallet count (Telegram)

After the Google Sheets row is appended, `wf_gsheet_registry_update` triggers (in parallel):
- `wf_manual_driver_input` → Telegram prompt for driver name (Cyrillic, 2–3 words)
- `wf_manual_pallet_input` → Telegram prompt for pallet count (positive integer)

### 8. UPD creation in 1C + completeness check

When each input is received, the respective workflow triggers `wf_1c_preparation` which:
1. Calls `POST {ONEC_API_BASE_URL}/orders/{onec_order_id}/upd` (driver_name + pallet_count)
2. Saves `upd_id` and `invoice_ids` to `shipments`
3. Triggers `wf_completeness_check`

`wf_completeness_check` runs the **6-condition gate** (see below). Once all conditions pass it triggers `wf_final_shipment_bundle`.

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

## Mandatory document requirements

`mandatory_doc_requirements` table stores which document types are required per trading network + SKU. Fields: `network_id`, `sku`, `doc_type`, `is_required`, `notes`. The check runs after every warehouse notice and alerts via Telegram if any required doc is missing or expired.

## Document expiry alerting

`wf_doc_expiry_monitor` runs daily at 08:00 and also on every new doc extraction. Documents with `expiry_date <= TODAY + 10 days` trigger a Telegram alert (changed from 14 to 10 days).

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
    └─▶ wf_master_order (event router)
            ├─▶ [edi_order_received]     wf_edi_order_intake
            │       → (bidding) → EDI auto-confirm → (waiting_for_signature)
            │       └─▶ wf_signature_confirmation  ◀── EDI portal callback (NOT Telegram)
            │               → (signed) → POST /1c/orders → (sent_to_1c)
            │
            ├─▶ [order_details_received] wf_order_details_processing
            │       → insert lines → auto-link docs
            │       └─▶ wf_warehouse_notice  (TG: table without prices)
            │               ├─▶ wf_mandatory_doc_check  (TG alert if missing)
            │               └─▶ wf_gsheet_registry_update  (append row to Google Sheets)
            │                       ├─▶ wf_manual_driver_input  ──▶ wf_telegram_manual_request
            │                       └─▶ wf_manual_pallet_input  ──▶ wf_telegram_manual_request
            │                               └─▶ wf_1c_preparation (POST /1c/upd)
            │                                       └─▶ wf_completeness_check (6-condition gate)
            │                                               └─▶ wf_final_shipment_bundle
            │
            └─▶ [manual_retry]           Retry Handler

Doc upload webhook
    └─▶ wf_master_docs
            └─▶ wf_product_docs_ingest
                    └─▶ wf_entity_extraction
                            ├─▶ wf_doc_expiry_monitor  (alert if expiry ≤ 10 days)
                            └─▶ wf_label_data_preparation  (→ Zebra print)

CRON 08:00
    └─▶ wf_doc_expiry_monitor

Telegram callbacks
    └─▶ wf_tg_callback_router ──▶ resume relevant workflow

Telegram messages
    └─▶ wf_tg_message_router ──▶ wf_telegram_manual_request (resume)

All workflows ──▶ wf_error_handler (via n8n Error Trigger)
```

## Google Sheets credential setup

1. Create a Google service account with Sheets API access
2. Share the target spreadsheet with the service account email
3. In n8n UI: **Credentials → New → Google Sheets OAuth2 API** (or Service Account)
4. Name the credential exactly **"Google Sheets AXM Account"** (referenced in `wf_gsheet_registry_update`)
5. Set `GSHEET_SPREADSHEET_ID` and `GSHEET_REGISTRY_SHEET` in `.env`
