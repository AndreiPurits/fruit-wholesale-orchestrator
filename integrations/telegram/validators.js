'use strict';
// Input validators for Telegram manual request responses

const VALIDATORS = {
  /**
   * Cyrillic full name: 2-3 words, only Cyrillic characters and spaces
   * Examples: "Иванов Иван" | "Петров Сергей Николаевич"
   */
  cyrillic_fullname: (value) => {
    const trimmed = (value || '').trim();
    const valid = /^[А-ЯЁа-яё]+[\s][А-ЯЁа-яё]+([\s][А-ЯЁа-яё]+)?$/.test(trimmed);
    return {
      valid,
      hint: 'Формат: Иванов Иван Иванович (только кириллица, минимум 2 слова)'
    };
  },

  /**
   * Positive integer
   */
  positive_integer: (value) => {
    const trimmed = (value || '').trim();
    const n = parseInt(trimmed, 10);
    const valid = /^\d+$/.test(trimmed) && n > 0;
    return {
      valid,
      hint: 'Введите целое положительное число (например: 12)'
    };
  },

  /**
   * Non-empty string (fallback)
   */
  non_empty: (value) => {
    const valid = (value || '').trim().length > 0;
    return { valid, hint: 'Поле не может быть пустым' };
  }
};

/**
 * Validate a value against a named validator
 * @param {string} validatorName
 * @param {string} value
 * @returns {{ valid: boolean, hint: string }}
 */
function validate(validatorName, value) {
  const fn = VALIDATORS[validatorName] || VALIDATORS.non_empty;
  return fn(value);
}

module.exports = { validate, VALIDATORS };
