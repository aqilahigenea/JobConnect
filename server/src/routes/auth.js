'use strict';

const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const pool = require('../db');
const config = require('../config');
const { AppError, asyncHandler } = require('../utils/helpers');

const router = express.Router();

// Validasi format email sederhana
const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function signToken(user) {
  if (!config.JWT_SECRET) {
    throw new AppError(500, 'Konfigurasi JWT_SECRET belum diatur di server');
  }
  return jwt.sign(
    { id: user.id, email: user.email, nama: user.nama },
    config.JWT_SECRET,
    { expiresIn: config.JWT_EXPIRES_IN }
  );
}

// POST /auth/register
router.post('/register', asyncHandler(async (req, res) => {
  const { nama, email, password } = req.body || {};

  if (typeof nama !== 'string' || nama.trim().length === 0 || nama.trim().length > 150) {
    throw new AppError(400, 'Nama wajib diisi (maksimal 150 karakter)');
  }
  if (typeof email !== 'string' || !EMAIL_REGEX.test(email.trim())) {
    throw new AppError(400, 'Format email tidak valid');
  }

  const normalizedEmail = email.trim().toLowerCase();
  if (!normalizedEmail.endsWith(config.EMAIL_SUFFIX)) {
    throw new AppError(400, `Email harus berakhiran ${config.EMAIL_SUFFIX}`);
  }

  if (typeof password !== 'string' || password.length < 8) {
    throw new AppError(400, 'Password minimal 8 karakter');
  }

  // Cek apakah email sudah terdaftar
  const [existing] = await pool.query(
    'SELECT id FROM users WHERE email = ? LIMIT 1',
    [normalizedEmail]
  );
  if (existing.length > 0) {
    throw new AppError(409, 'Email sudah terdaftar');
  }

  const passwordHash = await bcrypt.hash(password, 10);
  const cleanNama = nama.trim();

  const [result] = await pool.query(
    'INSERT INTO users (email, password_hash, nama) VALUES (?, ?, ?)',
    [normalizedEmail, passwordHash, cleanNama]
  );

  const [rows] = await pool.query(
    'SELECT id, email, nama, created_at FROM users WHERE id = ?',
    [result.insertId]
  );
  const user = rows[0];
  const token = signToken(user);

  res.status(201).json({ token, user });
}));

// POST /auth/login
router.post('/login', asyncHandler(async (req, res) => {
  const { email, password } = req.body || {};

  if (typeof email !== 'string' || typeof password !== 'string' || !email.trim() || !password) {
    throw new AppError(400, 'Email dan password wajib diisi');
  }

  const normalizedEmail = email.trim().toLowerCase();
  const [rows] = await pool.query(
    'SELECT id, email, nama, password_hash, created_at FROM users WHERE email = ? LIMIT 1',
    [normalizedEmail]
  );

  if (rows.length === 0) {
    throw new AppError(401, 'Email atau password salah');
  }

  const row = rows[0];
  const isMatch = await bcrypt.compare(password, row.password_hash);
  if (!isMatch) {
    throw new AppError(401, 'Email atau password salah');
  }

  const user = {
    id: row.id,
    email: row.email,
    nama: row.nama,
    created_at: row.created_at,
  };
  const token = signToken(user);

  res.json({ token, user });
}));

module.exports = router;
