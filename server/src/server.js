'use strict';

/**
 * نقطة تشغيل السيرفر:  npm start
 */
const config = require('./config');
const app = require('./app');

const server = app.listen(config.port, config.host, () => {
  console.log(`✅ ERP Plus API running on http://${config.host}:${config.port} (${config.env})`);
  console.log(`   Health check: http://localhost:${config.port}/api/health`);
});

function shutdown(signal) {
  console.log(`\n${signal} received, closing server...`);
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(1), 5000).unref();
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('unhandledRejection', (err) => console.error('[unhandledRejection]', err));
