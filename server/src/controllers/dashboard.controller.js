'use strict';

const db = require('../db/database');
const { publicUser } = require('./auth.controller');

/**
 * بيانات لوحة التحكم.
 * الأرقام هنا تجريبية — اربطها لاحقاً بجداول المبيعات والمخزون الحقيقية.
 */
function monthlySales() {
  const base = [42, 55, 48, 61, 70, 66, 78, 84, 80, 92, 97, 105];
  return base.map((v, i) => ({ month: i + 1, value: v * 1000 }));
}

// GET /api/dashboard/summary
async function summary(req, res) {
  res.json({
    success: true,
    user: publicUser(req.user),
    stats: {
      sales: 1250000,
      purchases: 684000,
      customers: 342,
      products: 1287,
      invoices: 915,
      lowStock: 14,
      users: db.countUsers(),
    },
    monthlySales: monthlySales(),
    recentActivity: [
      { type: 'invoice', ref: 'INV-1042', amount: 12500, at: new Date(Date.now() - 3600e3).toISOString() },
      { type: 'purchase', ref: 'PO-311', amount: 48000, at: new Date(Date.now() - 5 * 3600e3).toISOString() },
      { type: 'customer', ref: 'CUS-342', amount: null, at: new Date(Date.now() - 26 * 3600e3).toISOString() },
      { type: 'stock', ref: 'SKU-7781', amount: null, at: new Date(Date.now() - 50 * 3600e3).toISOString() },
    ],
  });
}

module.exports = { summary };
