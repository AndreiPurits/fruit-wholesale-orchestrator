'use strict';
// Telegram message template registry
// Used as reference — actual rendering happens inside wf_telegram_notify Code nodes

const TEMPLATES = {
  signature_required: ({ order_id, network_id, edi_doc_url, case_id, request_id }) => ({
    text: `📋 *ТРЕБУЕТСЯ ПОДПИСЬ*\n\nЗаказ: \`${order_id}\`\nСеть: ${network_id}\n\nНеобходима электронная подпись на портале EDI.\nПосле подписания на портале процесс продолжится автоматически.\n\n👉 ${edi_doc_url}`,
    reply_markup: {
      inline_keyboard: [[
        { text: '✉️ Понял, открываю', callback_data: `sig_ack:${case_id}:${request_id}` }
      ]]
    }
  }),

  // NOTE: Telegram does NOT confirm the signature.
  // This button only sends an acknowledgement. Signature is confirmed
  // exclusively by the EDI portal callback to /webhook/signature-callback/{case_id}
  signature_confirmed: ({ order_id, signer_name }) => ({
    text: `✅ *Подпись подтверждена*\n\nЗаказ: \`${order_id}\`\nПодписант: ${signer_name}\nВремя: ${new Date().toLocaleString('ru-RU')}\nИсточник: EDI Portal\n\nПроцесс продолжен автоматически.`
  }),

  warehouse_notice: ({ order_id, order_lines, case_id, request_id }) => {
    const rows = order_lines.map(l =>
      `${l.product_name.padEnd(22)} ${String(l.quantity).padStart(6)} ${l.unit}`
    ).join('\n');
    const total = order_lines.reduce((s, l) => s + Number(l.quantity), 0);
    return {
      text: `📦 *ЗАЯВКА НА СБОРКУ*\n\nЗаказ: \`${order_id}\`\nДата: ${new Date().toLocaleDateString('ru-RU')}\n\n\`\`\`\nПозиция                 Кол-во Ед.\n${'─'.repeat(36)}\n${rows}\n${'─'.repeat(36)}\nИтого: ${order_lines.length} позиций | ${total} кг\n\`\`\``,
      reply_markup: {
        inline_keyboard: [[
          { text: '✅ Принято к сборке', callback_data: `warehouse_confirm:${case_id}:${request_id}` },
          { text: '⚠️ Есть вопрос',      callback_data: `warehouse_question:${case_id}:${request_id}` }
        ]]
      }
    };
  },

  doc_expiring_soon: ({ doc_number, doc_type, product_name, product_sku, expiry_date, case_id, doc_id }) => {
    const daysLeft = Math.ceil((new Date(expiry_date) - new Date()) / 86400000);
    return {
      text: `⚠️ *ДОКУМЕНТ ИСТЕКАЕТ ЧЕРЕЗ ${daysLeft} ДНЕЙ*\n\nДокумент: \`${doc_number}\`\nТип: ${doc_type}\nТовар: ${product_name} (\`${product_sku}\`)\nСрок: до ${expiry_date}`,
      reply_markup: {
        inline_keyboard: [[
          { text: '📄 Загрузить новый', callback_data: `doc_action_new:${case_id}:${doc_id}` },
          { text: '✅ Уже в работе',    callback_data: `doc_action_ok:${case_id}:${doc_id}` }
        ]]
      }
    };
  },

  doc_expired: ({ doc_number, product_name, product_sku, expiry_date }) => ({
    text: `🚨 *ДОКУМЕНТ ПРОСРОЧЕН — БЛОКИРОВКА*\n\nДокумент: \`${doc_number}\`\nТовар: ${product_name} (\`${product_sku}\`)\nИстёк: ${expiry_date}\n\n⛔ Заказы с этим SKU не могут быть завершены.\nЗагрузите актуальный документ немедленно.`
  }),

  error_alert: ({ source_workflow, error_type, case_id, error_message }) => ({
    text: `🔴 *ОШИБКА ОРКЕСТРАТОРА*\n\nWorkflow: \`${source_workflow}\`\nТип: \`${error_type}\`\nCase: \`${case_id || 'n/a'}\`\n\n${error_message || 'Нет деталей'}`
  })
};

module.exports = TEMPLATES;
