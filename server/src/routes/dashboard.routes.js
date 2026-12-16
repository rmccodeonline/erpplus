'use strict';

const express = require('express');
const ctrl = require('../controllers/dashboard.controller');
const { requireAuth } = require('../middleware/auth');
const asyncHandler = require('../utils/asyncHandler');

const router = express.Router();

router.get('/summary', requireAuth, asyncHandler(ctrl.summary));

module.exports = router;
