'use strict';

const config = require('../config');
const db = require('../db/database');
const { hashPassword, verifyPassword } = require('../security/password');
const {
  issueTokenPair,
  consumeRefreshToken,
  revokeRefreshToken,
} = require('../security/tokens');
const {
  validateEmail,
  validatePassword,
  validateName,
  validatePhone,
} = require('../utils/validators');
const { ApiError } = require('../middleware/errorHandler');

/** البيانات العامة فقط — لا نرسل hash أو بيانات حساسة */
function publicUser(u) {
  return {
    id: u.id,
    name: u.name,
    email: u.email,
    phone: u.phone,
    role: u.role,
    createdAt: u.createdAt,
    lastLoginAt: u.lastLoginAt,
  };
}

function reqMeta(req) {
  return { ip: req.ip, userAgent: req.get('user-agent') };
}

// POST /api/auth/register
async function register(req, res) {
  const { name, email, password, phone } = req.body || {};
  const errors = {};
  const n = validateName(name);
  const e = validateEmail(email);
  const p = validatePassword(password);
  const ph = validatePhone(phone);
  if (n.error) errors.name = n.error;
  if (e.error) errors.email = e.error;
  if (p.error) errors.password = p.error;
  if (ph.error) errors.phone = ph.error;
  if (Object.keys(errors).length) throw new ApiError(422, 'VALIDATION_ERROR', errors);

  if (db.findUserByEmail(e.value)) throw new ApiError(409, 'EMAIL_EXISTS');

  const now = new Date().toISOString();
  const user = await db.createUser({
    id: db.newId(),
    name: n.value,
    email: e.value,
    phone: ph.value,
    passwordHash: await hashPassword(p.value),
    // أول مستخدم يصبح مدير النظام
    role: db.countUsers() === 0 ? 'admin' : 'user',
    isActive: true,
    tokenVersion: 0,
    failedLogins: 0,
    lockUntil: null,
    createdAt: now,
    updatedAt: now,
    lastLoginAt: now,
  });

  const tokens = await issueTokenPair(user, reqMeta(req));
  res.status(201).json({ success: true, user: publicUser(user), ...tokens });
}

// POST /api/auth/login
async function login(req, res) {
  const { email, password } = req.body || {};
  const e = validateEmail(email);
  if (e.error || typeof password !== 'string' || !password) {
    throw new ApiError(422, 'VALIDATION_ERROR');
  }

  const user = db.findUserByEmail(e.value);

  // حساب مقفل مؤقتاً
  if (user && user.lockUntil && new Date(user.lockUntil).getTime() > Date.now()) {
    const minutes = Math.ceil((new Date(user.lockUntil).getTime() - Date.now()) / 60000);
    throw new ApiError(423, 'ACCOUNT_LOCKED', { minutes });
  }

  const ok = await verifyPassword(password, user && user.passwordHash);
  if (!user || !ok) {
    if (user) {
      const failed = (user.failedLogins || 0) + 1;
      const patch = { failedLogins: failed };
      if (failed >= config.security.maxLoginAttempts) {
        patch.failedLogins = 0;
        patch.lockUntil = new Date(Date.now() + config.security.lockTimeMs).toISOString();
      }
      await db.updateUser(user.id, patch);
    }
    // رسالة موحدة: لا نكشف هل الإيميل موجود أم لا
    throw new ApiError(401, 'INVALID_CREDENTIALS');
  }

  if (!user.isActive) throw new ApiError(403, 'ACCOUNT_DISABLED');

  await db.updateUser(user.id, {
    failedLogins: 0,
    lockUntil: null,
    lastLoginAt: new Date().toISOString(),
  });

  const tokens = await issueTokenPair(user, reqMeta(req));
  res.json({ success: true, user: publicUser(user), ...tokens });
}

// POST /api/auth/refresh
async function refresh(req, res) {
  const { refreshToken } = req.body || {};
  const user = await consumeRefreshToken(refreshToken);
  if (!user || !user.isActive) throw new ApiError(401, 'INVALID_REFRESH_TOKEN');
  const tokens = await issueTokenPair(user, reqMeta(req));
  res.json({ success: true, ...tokens });
}

// POST /api/auth/logout
async function logout(req, res) {
  const { refreshToken } = req.body || {};
  await revokeRefreshToken(refreshToken);
  res.json({ success: true });
}

// POST /api/auth/logout-all  (يتطلب تسجيل الدخول)
async function logoutAll(req, res) {
  await db.revokeAllForUser(req.user.id);
  await db.updateUser(req.user.id, { tokenVersion: (req.user.tokenVersion || 0) + 1 });
  res.json({ success: true });
}

// GET /api/auth/me
async function me(req, res) {
  res.json({ success: true, user: publicUser(req.user) });
}

module.exports = { register, login, refresh, logout, logoutAll, me, publicUser };
