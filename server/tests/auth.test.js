'use strict';

const { test, before, after } = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const os = require('os');
const path = require('path');

const tmpDb = path.join(os.tmpdir(), `erpplus-test-${process.pid}.json`);
process.env.DB_FILE = tmpDb;
process.env.BCRYPT_ROUNDS = '4';
process.env.MAX_LOGIN_ATTEMPTS = '3';

const app = require('../src/app');
let server;
let base;

before(async () => {
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://127.0.0.1:${server.address().port}/api`;
});
after(() => {
  server.close();
  fs.rmSync(tmpDb, { force: true });
});

async function call(method, url, body, token) {
  const res = await fetch(base + url, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, body: await res.json() };
}

const user = { name: 'Ahmed Ali', email: 'Ahmed@Test.com', password: 'Passw0rd!', phone: '+967777123456' };
let tokens;

test('health', async () => {
  const r = await call('GET', '/health');
  assert.equal(r.status, 200);
});

test('register validates input', async () => {
  const r = await call('POST', '/auth/register', { name: 'a', email: 'bad', password: '123' });
  assert.equal(r.status, 422);
  assert.ok(r.body.details.email && r.body.details.password && r.body.details.name);
});

test('register works and first user is admin', async () => {
  const r = await call('POST', '/auth/register', user);
  assert.equal(r.status, 201);
  assert.equal(r.body.user.email, 'ahmed@test.com');
  assert.equal(r.body.user.role, 'admin');
  assert.equal(r.body.user.passwordHash, undefined);
  assert.ok(r.body.accessToken && r.body.refreshToken);
});

test('duplicate email rejected', async () => {
  const r = await call('POST', '/auth/register', user);
  assert.equal(r.status, 409);
});

test('login + protected dashboard', async () => {
  const r = await call('POST', '/auth/login', { email: user.email, password: user.password });
  assert.equal(r.status, 200);
  tokens = r.body;
  const d = await call('GET', '/dashboard/summary', null, tokens.accessToken);
  assert.equal(d.status, 200);
  assert.ok(d.body.stats.sales > 0);
  const noAuth = await call('GET', '/dashboard/summary');
  assert.equal(noAuth.status, 401);
});

test('refresh rotation and reuse detection', async () => {
  const r1 = await call('POST', '/auth/refresh', { refreshToken: tokens.refreshToken });
  assert.equal(r1.status, 200);
  const reuse = await call('POST', '/auth/refresh', { refreshToken: tokens.refreshToken });
  assert.equal(reuse.status, 401);
  // after reuse all sessions revoked
  const r2 = await call('POST', '/auth/refresh', { refreshToken: r1.body.refreshToken });
  assert.equal(r2.status, 401);
});

test('account locks after failed attempts', async () => {
  for (let i = 0; i < 3; i++) {
    const r = await call('POST', '/auth/login', { email: user.email, password: 'wrongPass1' });
    assert.equal(r.status, 401);
  }
  const locked = await call('POST', '/auth/login', { email: user.email, password: user.password });
  assert.equal(locked.status, 423);
});
