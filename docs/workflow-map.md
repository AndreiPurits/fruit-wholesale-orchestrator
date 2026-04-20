# Workflow Map (v3)

## Event → Workflow → Result

| Event | Source | Trigger | Workflow | Result |
|-------|--------|---------|----------|--------|
| EDI order received | EDI | Webhook POST /order-event | wf_edi_order_intake | case created, order status: bidding → EDI auto-confirm → waiting_for_signature |
| — | n8n | Execute WF | wf_signature_confirmation | Telegram notified with portal link, Wait node active |
| Signature completed | EDI portal | Webhook POST /signature-callback/{case_id} | wf_signature_confirmation resume | order: signed → POST /1c/orders → onec_order_id saved, order: sent_to_1c |
| Order details received | EDI | Webhook POST /order-event | wf_order_details_processing | lines saved, docs auto-linked by SKU |
| — | n8n | Execute WF (sequential) | wf_warehouse_notice | TG table sent (no prices), order: sent_to_warehouse |
| — | n8n | Execute WF (parallel) | wf_mandatory_doc_check | checks required docs per network+SKU; TG alert if missing |
| — | n8n | Execute WF (parallel) | wf_gsheet_registry_update | row appended to Google Sheets "Реестр УПД AXM" |
| — | n8n | Execute WF (from gsheet wf) | wf_manual_driver_input | shipment: waiting_for_driver, Telegram prompt sent |
| — | n8n | Execute WF (from gsheet wf) | wf_manual_pallet_input | shipment: waiting_for_pallets, Telegram prompt sent |
| User sends driver name | Telegram msg | Webhook POST /tg-message | wf_tg_message_router → wf_telegram_manual_request | driver_name saved → wf_1c_preparation |
| User sends pallet count | Telegram msg | Webhook POST /tg-message | wf_tg_message_router → wf_telegram_manual_request | pallet_count saved → wf_1c_preparation |
| — | n8n | Execute WF | wf_1c_preparation | POST /1c/upd → upd_id + invoice_ids saved, shipment: 1c_created |
| — | n8n | Execute WF | wf_completeness_check | 6-condition gate; passes → wf_final_shipment_bundle |
| completeness_check passes | n8n internal | Execute WF | wf_final_shipment_bundle | bundle.json in S3, order: completed |
| warehouse_confirm button | Telegram callback | Webhook POST /tg-callback | wf_tg_callback_router | manual_request completed |
| sig_ack button | Telegram callback | Webhook POST /tg-callback | wf_tg_callback_router | sends acknowledgement, no status change |
| Document uploaded | API | Webhook POST /doc-upload | wf_product_docs_ingest | doc saved to S3, status: pending_extraction |
| — | n8n | Execute WF | wf_entity_extraction | entities extracted, status: extracted |
| — | n8n | Execute WF | wf_doc_expiry_monitor | expiry_status set, TG alert if expiry ≤ 10 days |
| — | n8n | Execute WF | wf_label_data_preparation | label_ready=true, ZPL queued to Zebra |
| CRON 08:00 | Scheduler | CRON | wf_doc_expiry_monitor | all docs checked, expired/expiring-soon notified |
| Any failure | n8n Error Trigger | Error | wf_error_handler | DLQ entry, admin Telegram alert |

## Webhook registry

| Path | Method | Handler workflow |
|------|--------|----------------|
| /webhook/order-event | POST | wf_master_order |
| /webhook/signature-callback/{case_id} | POST | wf_signature_confirmation (Wait node resume) |
| /webhook/doc-upload | POST | wf_master_docs |
| /webhook/tg-callback | POST | wf_tg_callback_router |
| /webhook/tg-message | POST | wf_tg_message_router |

## Status transition diagrams

### order_status
```
bidding
    │ [EDI auto-confirm]
    ▼
waiting_for_signature
    │ [EDI portal callback]
    ▼
signed
    │ [POST /1c/orders]
    ▼
sent_to_1c
    │ [EDI sends order details]
    ▼
order_details_received
    │
    ▼
sent_to_warehouse
    │ [GSheets row appended → driver + pallet inputs triggered]
    ▼
waiting_for_manual_data ──▶ ready_for_1c ──▶ 1c_processing ──▶ completed
                                                                     │
                                                        failed ◀─────┘ (any step)
                                                     cancelled (manual)
```

### document_status
```
pending_extraction ──▶ extracting ──▶ extracted ──▶ expiring_soon ──▶ expired
                               │                          ↑
                               └──▶ extraction_failed    └── (≤ 10 days to expiry)
```

### shipment_status
```
draft ──▶ waiting_for_driver ──▶ waiting_for_pallets ──▶ pending_1c ──▶ 1c_created ──▶ ready ──▶ dispatched
                                                                                                      │
                                                                              failed ◀────────────────┘
```

## New workflows (v3)

| Workflow | Location | Purpose |
|----------|----------|---------|
| `wf_gsheet_registry_update` | workflows/order/ | Appends row to Google Sheets "Реестр УПД AXM"; triggers driver + pallet inputs |
| `wf_mandatory_doc_check` | workflows/order/ | Checks mandatory docs per network+SKU; TG alert if missing |
