
const express = require('express');
const helmet = require('helmet');
const { ApiError } = require('./errors');
const { requireAuth, requireRole } = require('./auth');

const app = express();

app.disable('x-powered-by');
app.use(helmet());
app.use(express.json({ limit: '200kb' }));

// Health check
app.get('/health', (req, res) => {
  res.json({ ok: true });
});

// Authentication
app.use('/api/auth', require('./routes/auth'));

// Student clubs are readable by verified users; only admins can manage them.
app.use('/api/clubs', requireAuth, require('./routes/clubs'));

// Authenticated question bank; uploads stay pending until reviewed.
app.use('/api/question-bank', requireAuth, require('./routes/question-bank'));

// Authenticated academic calendar; only admins can manage events.
app.use('/api/calendar', requireAuth, require('./routes/calendar'));

// Authenticated class routine feed; only admins can modify entries.
app.use('/api/routine', requireAuth, require('./routes/routine'));

// Authenticated device registration for Firebase Cloud Messaging.
app.use('/api/push-tokens', requireAuth, require('./routes/push-tokens'));

// Teacher assignments, student submissions and assignment file access.
app.use('/api/assignments', requireAuth, require('./routes/assignments'));

// Authenticated notice and CR announcement feeds.
app.use('/api/notices', requireAuth, require('./routes/notices'));
app.use('/api/cr-announcements', requireAuth, require('./routes/cr-announcements'));

// Authenticated university directory; administrators manage faculty records.
app.use('/api/directory', requireAuth, require('./routes/directory'));

// Teacher profile and assigned classes
app.use('/api/teacher-profile', requireAuth, requireRole('teacher'), require('./routes/teacher-profile'));

// Teacher routes
app.use(
  '/api/sheets',
  requireAuth,
  requireRole('teacher'),
  require('./routes/sheets')
);

// Admin routes
app.use(
  '/api/admin',
  requireAuth,
  requireRole('admin'),
  require('./routes/admin')
);

// Student routes
app.use(
  '/api/me',
  requireAuth,
  requireRole('student'),
  require('./routes/me')
);

// Not found
app.use((req, res) => {
  res.status(404).json({ error: 'Not found' });
});

// Error handler
app.use((err, req, res, next) => { // eslint-disable-line no-unused-vars
  if (err && err.code === 'LIMIT_FILE_SIZE') {
    return res.status(413).json({ error: 'File is too large. Maximum upload size is 50 MB.' });
  }

  if (err instanceof ApiError) {
    console.error('API ERROR:', err.status, err.message);
    return res.status(err.status).json({
      error: err.message,
      details: err.details
    });
  }

  if (err.expose && err.status && err.status < 500) {
    return res.status(err.status).json({
      error: 'Invalid request'
    });
  }

  if (err.code && String(err.code).startsWith('23')) {
    return res.status(409).json({
      error: 'Data conflict'
    });
  }

  console.error(err);

  res.status(500).json({
    error: 'Internal server error'
  });
});

module.exports = app;
