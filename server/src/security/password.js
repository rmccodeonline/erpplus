'use strict';

/**
 * تشفير كلمات المرور باستخدام bcrypt (لا تُخزّن كلمة المرور الأصلية أبداً)
 */
const bcrypt = require('bcryptjs');
const config = require('../config');

// hash وهمي يُستخدم عند عدم وجود المستخدم حتى يكون زمن الاستجابة متساوياً
// (يمنع اكتشاف الإيميلات المسجلة عبر قياس الوقت)
const DUMMY_HASH = bcrypt.hashSync('dummy-password-for-timing', 10);

async function hashPassword(plain) {
  return bcrypt.hash(plain, config.security.bcryptRounds);
}

async function verifyPassword(plain, hash) {
  return bcrypt.compare(plain, hash || DUMMY_HASH);
}

module.exports = { hashPassword, verifyPassword };
