'use strict';

/**
 * التحقق من المدخلات — نفس القواعد المطبقة في التطبيق (lib/core/security/validators.dart)
 */
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const PHONE_RE = /^\+?[0-9]{7,15}$/;

function clean(value) {
  // إزالة المسافات الزائدة ورموز التحكم
  return String(value ?? '')
    .replace(/[\u0000-\u001F\u007F]/g, '')
    .trim();
}

function validateEmail(email) {
  const e = clean(email).toLowerCase();
  if (!e) return { error: 'EMAIL_REQUIRED' };
  if (e.length > 120 || !EMAIL_RE.test(e)) return { error: 'EMAIL_INVALID' };
  return { value: e };
}

function validatePassword(password) {
  const p = String(password ?? '');
  if (!p) return { error: 'PASSWORD_REQUIRED' };
  if (p.length < 8) return { error: 'PASSWORD_TOO_SHORT' };
  if (p.length > 72) return { error: 'PASSWORD_TOO_LONG' }; // حد bcrypt
  if (!/[A-Za-z]/.test(p) || !/[0-9]/.test(p)) return { error: 'PASSWORD_WEAK' };
  return { value: p };
}

function validateName(name) {
  const n = clean(name).replace(/\s+/g, ' ');
  if (!n) return { error: 'NAME_REQUIRED' };
  if (n.length < 3 || n.length > 60) return { error: 'NAME_INVALID' };
  if (/[<>"'`;{}]/.test(n)) return { error: 'NAME_INVALID' };
  return { value: n };
}

function validatePhone(phone) {
  const p = clean(phone).replace(/[\s-]/g, '');
  if (!p) return { value: null }; // اختياري
  if (!PHONE_RE.test(p)) return { error: 'PHONE_INVALID' };
  return { value: p };
}

module.exports = { validateEmail, validatePassword, validateName, validatePhone, clean };
