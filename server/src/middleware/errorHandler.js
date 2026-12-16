'use strict';

/**
 * معالجة الأخطاء الموحدة — لا تُرسل تفاصيل داخلية (stack) للعميل
 */
class ApiError extends Error {
  constructor(status, code, details) {
    super(code);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

function notFound(_req, _res, next) {
  next(new ApiError(404, 'NOT_FOUND'));
}

// eslint-disable-next-line no-unused-vars
function errorHandler(err, _req, res, _next) {
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ success: false, code: 'INVALID_JSON' });
  }
  if (err.type === 'entity.too.large') {
    return res.status(413).json({ success: false, code: 'PAYLOAD_TOO_LARGE' });
  }
  if (err instanceof ApiError) {
    const body = { success: false, code: err.code };
    if (err.details) body.details = err.details;
    return res.status(err.status).json(body);
  }
  console.error('[error]', err);
  return res.status(500).json({ success: false, code: 'SERVER_ERROR' });
}

module.exports = { ApiError, notFound, errorHandler };
