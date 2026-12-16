'use strict';

/**
 * قاعدة بيانات بسيطة في ملف JSON (بدون تثبيت أي برنامج إضافي).
 * الكتابة ذرّية (ملف مؤقت ثم إعادة تسمية) لمنع تلف البيانات.
 * يمكن استبدالها لاحقاً بـ MySQL / PostgreSQL بنفس الدوال.
 */
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const config = require('../config');

const EMPTY = { users: [], refreshTokens: [] };

class Database {
  constructor(file) {
    this.file = file;
    this.data = null;
    this._queue = Promise.resolve();
  }

  load() {
    fs.mkdirSync(path.dirname(this.file), { recursive: true });
    if (!fs.existsSync(this.file)) {
      this.data = JSON.parse(JSON.stringify(EMPTY));
      this._writeSync();
    } else {
      const raw = fs.readFileSync(this.file, 'utf8');
      this.data = { ...EMPTY, ...JSON.parse(raw || '{}') };
    }
    return this;
  }

  _writeSync() {
    const tmp = `${this.file}.${process.pid}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(this.data, null, 2), { mode: 0o600 });
    fs.renameSync(tmp, this.file);
  }

  /** حفظ متسلسل لمنع تضارب الكتابة */
  save() {
    this._queue = this._queue.then(() => this._writeSync());
    return this._queue;
  }

  newId() {
    return crypto.randomUUID();
  }

  // ---------- Users ----------
  findUserByEmail(email) {
    const e = String(email).toLowerCase();
    return this.data.users.find((u) => u.email === e) || null;
  }

  findUserById(id) {
    return this.data.users.find((u) => u.id === id) || null;
  }

  async createUser(user) {
    this.data.users.push(user);
    await this.save();
    return user;
  }

  async updateUser(id, patch) {
    const u = this.findUserById(id);
    if (!u) return null;
    Object.assign(u, patch, { updatedAt: new Date().toISOString() });
    await this.save();
    return u;
  }

  countUsers() {
    return this.data.users.length;
  }

  // ---------- Refresh tokens (مخزنة كـ hash فقط) ----------
  async addRefreshToken(record) {
    this.data.refreshTokens.push(record);
    this._purgeExpired();
    await this.save();
  }

  findRefreshToken(tokenHash) {
    return this.data.refreshTokens.find((t) => t.tokenHash === tokenHash) || null;
  }

  async revokeRefreshToken(tokenHash) {
    const t = this.findRefreshToken(tokenHash);
    if (t) {
      t.revokedAt = new Date().toISOString();
      await this.save();
    }
  }

  async revokeAllForUser(userId) {
    const now = new Date().toISOString();
    this.data.refreshTokens.forEach((t) => {
      if (t.userId === userId && !t.revokedAt) t.revokedAt = now;
    });
    await this.save();
  }

  _purgeExpired() {
    const now = Date.now();
    this.data.refreshTokens = this.data.refreshTokens.filter(
      (t) => new Date(t.expiresAt).getTime() > now
    );
  }
}

const db = new Database(config.dbFile).load();
module.exports = db;
