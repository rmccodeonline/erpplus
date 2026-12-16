'use strict';

/**
 * إعدادات السيرفر المركزية — تُقرأ من ملف .env
 */
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '..', '.env') });

const env = process.env.NODE_ENV || 'development';

function required(name, fallbackForDev) {
  const value = process.env[name];
  if (value && value.length > 0) return value;
  if (env !== 'production' && fallbackForDev) {
    console.warn(`[config] ${name} غير مضبوط — يتم استخدام قيمة تطوير مؤقتة. لا تستخدمها في الإنتاج!`);
    return fallbackForDev;
  }
  throw new Error(`[config] Missing required env variable: ${name}`);
}

const config = {
  env,
  isProduction: env === 'production',
  port: parseInt(process.env.PORT || '3000', 10),
  host: process.env.HOST || '0.0.0.0',

  jwt: {
    accessSecret: required('JWT_ACCESS_SECRET', 'dev_access_secret_change_me_0123456789abcdef'),
    refreshSecret: required('JWT_REFRESH_SECRET', 'dev_refresh_secret_change_me_0123456789abcdef'),
    accessExpires: process.env.JWT_ACCESS_EXPIRES || '15m',
    refreshExpiresDays: parseInt(process.env.JWT_REFRESH_EXPIRES_DAYS || '7', 10),
    issuer: 'erpplus-api',
  },

  security: {
    bcryptRounds: parseInt(process.env.BCRYPT_ROUNDS || '12', 10),
    maxLoginAttempts: parseInt(process.env.MAX_LOGIN_ATTEMPTS || '5', 10),
    lockTimeMs: parseInt(process.env.LOCK_TIME_MINUTES || '15', 10) * 60 * 1000,
  },

  corsOrigins: (process.env.CORS_ORIGINS || '*')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean),

  dbFile: process.env.DB_FILE || path.join(__dirname, '..', '..', 'data', 'db.json'),
};

if (config.jwt.accessSecret === config.jwt.refreshSecret) {
  throw new Error('[config] JWT_ACCESS_SECRET and JWT_REFRESH_SECRET must be different');
}

module.exports = config;
