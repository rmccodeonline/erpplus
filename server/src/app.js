'use strict';

/**
 * تهيئة تطبيق Express وطبقات الحماية
 */
const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const config = require('./config');
const { apiLimiter } = require('./middleware/rateLimiter');
const { notFound, errorHandler } = require('./middleware/errorHandler');
const authRoutes = require('./routes/auth.routes');
const dashboardRoutes = require('./routes/dashboard.routes');

const app = express();

app.disable('x-powered-by');
app.set('trust proxy', 1);

// رؤوس أمان HTTP
app.use(helmet());

// CORS
app.use(
  cors({
    origin: config.corsOrigins.includes('*') ? true : config.corsOrigins,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
    allowedHeaders: ['Content-Type', 'Authorization', 'Accept-Language'],
    maxAge: 600,
  })
);

// حد حجم الطلب لمنع الإغراق
app.use(express.json({ limit: '20kb' }));

// منع التخزين المؤقت للردود الحساسة
app.use('/api', (_req, res, next) => {
  res.set('Cache-Control', 'no-store');
  next();
});

app.use('/api', apiLimiter);

app.get('/api/health', (_req, res) =>
  res.json({ success: true, status: 'ok', time: new Date().toISOString() })
);
app.use('/api/auth', authRoutes);
app.use('/api/dashboard', dashboardRoutes);

app.use(notFound);
app.use(errorHandler);

module.exports = app;
