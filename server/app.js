'use strict';

const express = require('express');
const cors = require('cors');

const authRoutes = require('./src/routes/auth');
const jobsRoutes = require('./src/routes/jobs');
const applicationsRoutes = require('./src/routes/applications');
const preferencesRoutes = require('./src/routes/preferences');
const notificationsRoutes = require('./src/routes/notifications');
const employerRoutes = require('./src/routes/employer');
const devicesRoutes = require('./src/routes/devices');
const errorHandler = require('./src/middleware/errorHandler');

const app = express();

// Middleware global
app.use(cors());
app.use(express.json());

// Endpoint dasar untuk memeriksa server hidup
app.get('/', (req, res) => {
  res.json({ status: 'ok', service: 'JobConnect API' });
});

// Daftarkan semua grup route
app.use('/auth', authRoutes);
app.use('/', jobsRoutes);
app.use('/applications', applicationsRoutes);
app.use('/preferences', preferencesRoutes);
app.use('/notifications', notificationsRoutes);
app.use('/employer', employerRoutes);
app.use('/devices', devicesRoutes);

// Handler 404 untuk endpoint yang tidak dikenali
app.use((req, res) => {
  res.status(404).json({ error: 'Endpoint tidak ditemukan' });
});

// Error handler terpusat
app.use(errorHandler);

module.exports = app;
