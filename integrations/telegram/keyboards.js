'use strict';
// Reusable Telegram inline_keyboard layouts

const keyboards = {
  signatureAck: (case_id, request_id) => ({
    inline_keyboard: [[
      { text: '✉️ Понял, открываю', callback_data: `sig_ack:${case_id}:${request_id}` }
    ]]
  }),

  warehouseConfirm: (case_id, request_id) => ({
    inline_keyboard: [[
      { text: '✅ Принято к сборке', callback_data: `warehouse_confirm:${case_id}:${request_id}` },
      { text: '⚠️ Есть вопрос',      callback_data: `warehouse_question:${case_id}:${request_id}` }
    ]]
  }),

  docAction: (case_id, doc_id) => ({
    inline_keyboard: [[
      { text: '📄 Загрузить новый', callback_data: `doc_action_new:${case_id}:${doc_id}` },
      { text: '✅ Уже в работе',    callback_data: `doc_action_ok:${case_id}:${doc_id}` }
    ]]
  }),

  manualRetry: (case_id) => ({
    inline_keyboard: [[
      { text: '🔄 Повторить', callback_data: `manual_retry:${case_id}:` }
    ]]
  })
};

module.exports = keyboards;
