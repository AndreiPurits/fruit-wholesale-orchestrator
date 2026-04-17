'use strict';
/**
 * EDI Adapter — converts EDI payloads to internal order format.
 * In Phase 1, EDI sends JSON directly. In Phase 2, replace parseEdifact
 * with a real EDIFACT/XML parser.
 */

/**
 * Normalize an incoming EDI order payload to internal order format.
 * @param {object} raw - Raw payload from EDI webhook
 * @returns {object} Normalized order object matching order.schema.json
 */
function normalizeEdiOrder(raw) {
  // Phase 1: assume EDI already sends JSON matching our schema
  // Phase 2: parse EDIFACT UNH/BGM/LIN segments here
  return {
    order_id:           raw.order_id   || raw.orderId   || raw.ORDER_ID,
    network_id:         raw.network_id || raw.networkId || raw.BUYER_CODE,
    bid_reference:      raw.bid_reference || raw.bidRef || null,
    edi_doc_url:        raw.edi_doc_url   || raw.signUrl || null,
    responsible_chat_id: raw.responsible_chat_id || process.env.TELEGRAM_RESPONSIBLE_CHAT_ID,
    warehouse_chat_ids: raw.warehouse_chat_ids
      || (process.env.TELEGRAM_WAREHOUSE_CHAT_IDS || '').split(',').filter(Boolean),
    raw_edi_payload: raw
  };
}

/**
 * Normalize EDI order detail payload (positions + quantities)
 * @param {object} raw
 * @returns {{ order_id: string, order_lines: Array }}
 */
function normalizeOrderDetails(raw) {
  const lines = (raw.order_lines || raw.lines || raw.LINE_ITEMS || []).map(l => ({
    sku:          l.sku          || l.SKU          || l.article_code,
    product_name: l.product_name || l.name         || l.DESCRIPTION,
    quantity:     Number(l.quantity || l.QTY || l.qty),
    unit:         l.unit         || l.UOM          || 'кг'
  }));
  return {
    order_id:    raw.order_id || raw.orderId,
    order_lines: lines
  };
}

module.exports = { normalizeEdiOrder, normalizeOrderDetails };
