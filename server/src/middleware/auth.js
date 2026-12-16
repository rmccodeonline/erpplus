'use strict';

/**
 * حماية المسارات: يتحقق من Access Token في الهيدر Authorization: Bearer <token>
 */
const { verifyAccessToken } = require('../security/tokens');
const db = require('../db/database');
const { ApiError } = require('./errorHandler');

function requireAuth(req, _res, next) {
  const header = req.headers.authorization || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) {
    return next(new ApiError(401, 'UNAUTHORIZED'));
  }
  try {
    const payload = verifyAccessToken(token);
    const user = db.findUserById(payload.sub);
    if (!user || !user.isActive || (user.tokenVersion || 0) !== payload.tv) {
      return next(new ApiError(401, 'UNAUTHORIZED'));
    }
    req.user = user;
    return next();
  } catch (err) {
    const code = err.name === 'TokenExpiredError' ? 'TOKEN_EXPIRED' : 'UNAUTHORIZED';
    return next(new ApiError(401, code));
  }
}

function requireRole(...roles) {
  return (req, _res, next) => {
    if (!req.user || !roles.includes(req.user.role)) {
      return next(new ApiError(403, 'FORBIDDEN'));
    }
    return next();
  };
}

module.exports = { requireAuth, requireRole };
