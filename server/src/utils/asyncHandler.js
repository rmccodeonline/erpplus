'use strict';

/** يمرر أخطاء الدوال async إلى معالج الأخطاء */
module.exports = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
