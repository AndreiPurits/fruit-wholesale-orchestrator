# Workflow Map

## Event → Workflow → Result

| Event | Source | Trigger | Workflow | Result |
|-------|--------|---------|----------|--------|
| EDI order received | EDI | Webhook POST /order-event | wf_edi_order_intake | case created, order status: waiting_for_signature |
| — | n8n | Execute WF | wf_signature_confirmation | Telegram notified, Wait node active |
| Signature completed | EDI portal | Webhook POST /signature-callback/{case_id} | wf_signature_confirmation resume | order status: signed |
| Order details received | EDI | Webhook POST /order-event | wf_order_details_processing | lines saved, docs auto-linked by SKU |
| — | n8n | Execute WF | wf_warehouse_notice | Telegram table sent, order: sent_to_warehouse |
| — | n8n | Execute WF | wf_manual_driver_input | shipment: waiting_for_driver, Telegram prompt sent |
| — | n8n | Execute WF | wf_manual_pallet_input | shipment: waiting_for_pallets, Telegram prompt sent |
| User sends driver name | Telegram msg | Webhook POST /tg-message | wf_tg_message_router → wf_telegram_manual_request | driver_name saved |
| User sends pallet count | Telegram msg | Webhook POST /tg-message | wf_tg_message_router → wf_telegram_manual_request | pallet_count saved |
| warehouse_confirm button | Telegram callback | Webhook POST /tg-callback | wf_tg_callback_router | manual_request completed |
| sig_ack button | Telegram callback | Webhook POST /tg-callback | wf_tg_callback_router | sends acknowledgement, no status change |
| driver + pallets ready | n8n internal | Execute WF | wf_1c_preparation | upd_id saved, shipment: 1c_created |
| completeness_check passes | n8n internal | Execute WF | wf_final_shipment_bundle | bundle.json in S3, order: completed |
| Document uploaded | API | Webhook POST /doc-upload | wf_product_docs_ingest | doc saved to S3, status: pending_extraction |
| — | n8n | Execute WF | wf_entity_extraction | entities extracted, status: extracted |
| — | n8n | Execute WF | wf_doc_expiry_monitor | expiry_status set, Telegram warning if needed |
| — | n8n | Execute WF | wf_label_data_preparation | label_ready=true, ZPL queued |
| CRON 08:00 | Scheduler | CRON | wf_doc_expiry_monitor | all docs checked, expired/expiring notified |
| Any failure | n8n Error Trigger | Error | wf_error_handler | DLQ entry, admin Telegram alert |

## Webhook registry

| Path | Method | Handler workflow |
|------|--------|----------------|
| /webhook/order-event | POST | wf_master_order |
| /webhook/signature-callback/{case_id} | POST | wf_master_order (event: signature_completed) |
| /webhook/doc-upload | POST | wf_master_docs |
| /webhook/tg-callback | POST | wf_tg_callback_router |
| /webhook/tg-message | POST | wf_tg_message_router |

## Status transition diagrams

### order_status
```
waiting_for_signature
    │ [EDI portal callback]
    ▼
signed
    │ [EDI sends order details]
    ▼
waiting_for_order_details ──▶ order_details_received
    │
    ▼
sent_to_warehouse
    │
    ▼
waiting_for_manual_data ──▶ ready_for_1c ──▶ 1c_processing ──▶ completed
                                                                     │
                                                        failed ◀─────┘ (any step)
```

### document_status
```
pending_extraction ──▶ extracting ──▶ extracted ──▶ expiring_soon ──▶ expired
                               │
                               └──▶ extraction_failed
```

### shipment_status
```
draft ──▶ waiting_for_driver ──▶ waiting_for_pallets ──▶ pending_1c ──▶ 1c_created ──▶ ready ──▶ dispatched
                                                                                                      │
                                                                              failed ◀────────────────┘
```
