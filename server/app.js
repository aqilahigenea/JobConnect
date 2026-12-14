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

app.use(cors());
app.use(express.json());

app.get('/', (req, res) => {
  res.json({ status: 'ok', service: 'JobConnect API' });
});

app.use('/auth', authRoutes);
app.use('/', jobsRoutes);
app.use('/applications', applicationsRoutes);
app.use('/preferences', preferencesRoutes);
app.use('/notifications', notificationsRoutes);
app.use('/employer', employerRoutes);
app.use('/devices', devicesRoutes);

app.use((req, res) => {
  res.status(404).json({ error: 'Endpoint tidak ditemukan' });
});

app.use(errorHandler);

module.exports = app;
