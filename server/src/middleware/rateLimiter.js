'use strict';

/**
 * تحديد معدل الطلبات لمنع هجمات التخمين (Brute force) والإغراق
 */
const rateLimit = require('express-rate-limit');

const handler = (_req, res) =>
  res.status(429).json({ success: false, code: 'TOO_MANY_REQUESTS' });

// عام: 300 طلب / 15 دقيقة لكل IP
const apiLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 300,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  handler,
});

// الدخول والتسجيل: 10 محاولات / 15 دقيقة لكل IP
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  skipSuccessfulRequests: true,
  handler,
});

module.exports = { apiLimiter, authLimiter };
