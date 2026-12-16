'use strict';

/**
 * إدارة التوكنات:
 *  - Access Token (JWT قصير العمر) للطلبات
 *  - Refresh Token (عشوائي، يُخزّن كـ SHA-256 فقط) مع تدوير عند كل تجديد
 */
const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const config = require('../config');
const db = require('../db/database');

function sha256(value) {
  return crypto.createHash('sha256').update(value).digest('hex');
}

function signAccessToken(user) {
  return jwt.sign(
    { sub: user.id, role: user.role, tv: user.tokenVersion || 0 },
    config.jwt.accessSecret,
    {
      expiresIn: config.jwt.accessExpires,
      issuer: config.jwt.issuer,
      algorithm: 'HS256',
    }
  );
}

function verifyAccessToken(token) {
  return jwt.verify(token, config.jwt.accessSecret, {
    issuer: config.jwt.issuer,
    algorithms: ['HS256'],
  });
}

async function issueRefreshToken(user, meta = {}) {
  const token = crypto.randomBytes(48).toString('base64url');
  const expiresAt = new Date(Date.now() + config.jwt.refreshExpiresDays * 24 * 60 * 60 * 1000);
  await db.addRefreshToken({
    id: db.newId(),
    userId: user.id,
    tokenHash: sha256(token),
    createdAt: new Date().toISOString(),
    expiresAt: expiresAt.toISOString(),
    revokedAt: null,
    ip: meta.ip || null,
    userAgent: meta.userAgent ? String(meta.userAgent).slice(0, 200) : null,
  });
  return token;
}

async function issueTokenPair(user, meta) {
  return {
    accessToken: signAccessToken(user),
    refreshToken: await issueRefreshToken(user, meta),
    tokenType: 'Bearer',
    expiresIn: config.jwt.accessExpires,
  };
}

/**
 * يتحقق من Refresh Token ويُبطله (تدوير).
 * إذا تم استخدام توكن مُبطل مسبقاً => احتمال سرقة، نُبطل كل جلسات المستخدم.
 */
async function consumeRefreshToken(token) {
  if (!token || typeof token !== 'string') return null;
  const record = db.findRefreshToken(sha256(token));
  if (!record) return null;

  if (record.revokedAt) {
    await db.revokeAllForUser(record.userId);
    return null;
  }
  if (new Date(record.expiresAt).getTime() <= Date.now()) return null;

  await db.revokeRefreshToken(record.tokenHash);
  return db.findUserById(record.userId);
}

async function revokeRefreshToken(token) {
  if (!token) return;
  await db.revokeRefreshToken(sha256(token));
}

module.exports = {
  signAccessToken,
  verifyAccessToken,
  issueTokenPair,
  consumeRefreshToken,
  revokeRefreshToken,
};
