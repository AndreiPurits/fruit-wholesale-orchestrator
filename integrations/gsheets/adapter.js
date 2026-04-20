/**
 * Google Sheets adapter — helper functions for the AXM registry.
 *
 * Credentials: configure "Google Sheets AXM Account" in the n8n credential
 * store using the service account JSON specified by GSHEET_CREDENTIALS_JSON.
 * Spreadsheet ID: GSHEET_SPREADSHEET_ID env var.
 * Sheet name:     GSHEET_REGISTRY_SHEET  env var (default: "Реестр УПД AXM").
 */

'use strict';

/**
 * Build a registry row object for the "Реестр УПД и транспорт (AXM)" sheet.
 *
 * @param {Object} order      - Row from orders table
 * @param {Object} shipment   - Row from shipments table
 * @param {string} caseId     - UUID
 * @returns {Object}          - Flat object with named columns (Russian headers)
 */
function buildRegistryRow(order, shipment, caseId) {
  const today = new Date().toLocaleDateString('ru-RU', { timeZone: 'Europe/Moscow' });
  return {
    'Дата':          today,
    'Торговая сеть': order.network_id || '',
    'Заказ':         order.order_id   || '',
    'case_id':       caseId           || '',
    'УПД':           shipment.upd_id  || 'ожидание',
    'Накладные':     Array.isArray(shipment.invoice_ids)
                       ? shipment.invoice_ids.join(', ')
                       : (shipment.invoice_ids || 'ожидание'),
    'Водитель':      shipment.driver_name  || 'ожидание',
    'Паллеты':       shipment.pallet_count != null ? String(shipment.pallet_count) : 'ожидание',
    '1С заказ':      shipment.onec_order_id || 'ожидание',
    'Статус':        order.status     || '',
    'Примечания':    '',
  };
}

/**
 * Column header order for the sheet (must match the actual spreadsheet columns A→K).
 */
const COLUMN_ORDER = [
  'Дата',
  'Торговая сеть',
  'Заказ',
  'case_id',
  'УПД',
  'Накладные',
  'Водитель',
  'Паллеты',
  '1С заказ',
  'Статус',
  'Примечания',
];

/**
 * Convert a row object to a flat values array ordered by COLUMN_ORDER.
 * Safe to pass as the values array to a googleSheets.append API call.
 */
function rowToValues(row) {
  return COLUMN_ORDER.map(col => row[col] ?? '');
}

module.exports = { buildRegistryRow, rowToValues, COLUMN_ORDER };
