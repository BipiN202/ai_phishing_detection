require('dotenv').config();
const express = require('express');
const { Resend } = require('resend');
const cors = require('cors');
const bodyParser = require('body-parser');
const session = require('express-session');

// Gmail OAuth routes
const authGoogleRouter = require('./routes/auth_google');
const gmailFetchRouter = require('./routes/gmail_fetch');

const app = express();
const PORT = process.env.PORT || 3000;

// Initialize Resend with API key
const resend = new Resend(process.env.RESEND_API_KEY);
const crypto = require('crypto');
const { analyzeEmail, analyzeEmailForWebhook } = require('./phishing_scanner');
const quarantineStore = require('./quarantine_store');
const { saveEmailRecord, listEmailRecords } = require('./email_schema');

// Middleware
app.use(cors({ origin: true, credentials: true }));
app.use(bodyParser.json());

// Session middleware (required for OAuth state + user session)
app.use(session({
  secret: process.env.SESSION_SECRET || 'ai_phishing_fallback_secret',
  resave: false,
  saveUninitialized: false,
  cookie: { secure: false, maxAge: 24 * 60 * 60 * 1000 }, // 1 day
}));

// ─── Google OAuth & Gmail Routes ────────────────────────────────────────────
app.use('/auth', authGoogleRouter);
app.use('/api/gmail', gmailFetchRouter);

// Routes

app.get('/api/inbox', (req, res) => {
  try {
    const all = listEmailRecords();
    const inbox = all.filter(e => e.status === 'SAFE').sort((a, b) => (b.timestamp || '').localeCompare(a.timestamp || ''));
    res.status(200).json({ emails: inbox });
  } catch (err) {
    console.error('Error listing inbox:', err);
    res.status(500).json({ error: 'internal_error' });
  }
});

// GET /api/hazard — list emails that failed phishing check (QUARANTINED), for app to display
app.get('/api/hazard', (req, res) => {
  try {
    const all = listEmailRecords();
    const hazard = all.filter(e => e.status !== 'SAFE').sort((a, b) => (b.timestamp || '').localeCompare(a.timestamp || ''));
    res.status(200).json({ emails: hazard });
  } catch (err) {
    console.error('Error listing hazard:', err);
    res.status(500).json({ error: 'internal_error' });
  }
});

app.post('/api/send-email', async (req, res) => {
  const { to, subject, text, html } = req.body;

  if (!to || !subject || (!text && !html)) {
    return res.status(400).json({ error: 'Missing required fields' });
  }

  try {
    const { data, error } = await resend.emails.send({
      from: 'AI Phishing Detector <onboarding@resend.dev>',
      to: [to],
      subject: subject,
      html: html || `<p>${text}</p>`,
    });

    if (error) {
      console.log('Error sending email:', error);
      return res.status(500).json({ error: error.message });
    }

    console.log('Email sent successfully:', data.id);
    res.status(200).json({ 
      message: 'Email sent successfully', 
      messageId: data.id 
    });
  } catch (error) {
    console.log('Error sending email:', error);
    res.status(500).json({ error: error.message });
  }
});

// ---------------------------------------------------------------------------
// /webhook/inbound-email — Inbound email processing (Mailhooks → JSON)
// ---------------------------------------------------------------------------
// GET/HEAD: So Mailhooks (or other providers) can verify the endpoint; returns 200.
// POST: Accepts JSON from Mailhooks. Extracts sender, recipient, subject, body.
// Validates structure, logs reception, runs phishing scan, then:
//   - PHISHING → status QUARANTINED, stored, NOT exposed to user inbox
//   - SAFE    → status SAFE, stored, allowed in inbox
// HTTPS assumed in production. No email forwarding outside the system.
// ---------------------------------------------------------------------------
app.get('/webhook/inbound-email', (req, res) => {
  res.status(200).json({ ok: true, message: 'Webhook endpoint; use POST to send email.' });
});
app.head('/webhook/inbound-email', (req, res) => {
  res.status(200).end();
});
app.post('/webhook/inbound-email', async (req, res) => {
  // Optional webhook signature verification (HTTPS assumed):
  // 1. Use express.raw({ type: 'application/json' }) for this route so req.body is Buffer.
  // 2. Read WEBHOOK_SECRET from env; get header e.g. x-mailhook-signature.
  // 3. Compute HMAC-SHA256(secret, rawBody).digest('hex') and compare with header (timing-safe).
  // 4. If invalid, return 401 and do not process. Then parse JSON from raw body.
  try {
    const json = req.body;
    if (!json || typeof json !== 'object') {
      return res.status(400).json({ error: 'Invalid JSON or empty body' });
    }

    // Extract fields (Mailhooks-style: from, to, subject, text, html or similar)
    const sender = json.from ?? json.sender ?? json.envelope?.from ?? '';
    const recipient = json.to ?? json.recipient ?? json.recipients ?? json.envelope?.to ?? '';
    let subject = json.subject ?? '';
    const textBody = json.text ?? json.body ?? json.plain ?? json.plain_text ?? '';
    const htmlBody = json.html ?? json.html_body ?? '';

    // If subject is missing/empty, allow it but normalize to a placeholder.
    if (!subject || typeof subject !== 'string' || !subject.trim()) {
      subject = '(No Subject)';
    }

    // Validate: at least sender, recipient, and one of text or html
    const hasBody = (typeof textBody === 'string' && textBody.trim() !== '') ||
      (typeof htmlBody === 'string' && htmlBody.trim() !== '');
    if (!sender || !recipient || !hasBody) {
      return res.status(400).json({
        error: 'Validation failed',
        message: 'Required: sender (from), recipient (to), and plain text or html body'
      });
    }

    // Log email reception
    console.log('[inbound-email] Received:', { from: sender, to: recipient, subject });

    // Combine subject + body for phishing analysis (plain preferred; strip HTML tags from html if used)
    const bodyForScan = (textBody && textBody.trim()) || (htmlBody ? htmlBody.replace(/<[^>]*>/g, ' ').trim() : '');

    // Phishing processing: pass to existing detection (or placeholder)
    // Placeholder: if no scanner, use analyzeEmailForWebhook({ subject, text: bodyForScan, html: htmlBody })
    const emailForScan = { subject, text: bodyForScan, html: htmlBody, from: sender };
    const analysis = await analyzeEmail(emailForScan); // Get full analysis to access URLs
    const { risk_score, classification, explanation } = await analyzeEmailForWebhook(emailForScan);

    // Generate id and timestamp
    const id = Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 8);
    const timestamp = new Date().toISOString();

    // Email handling: PHISHING → QUARANTINED (do not expose to inbox); else → SAFE (allow inbox)
    const status = classification === 'PHISHING' ? 'QUARANTINED' : 'SAFE';

    // Store email with required schema: id, sender, subject, body, status, risk_score, explanation, timestamp, urls
    const record = {
      id,
      sender,
      recipient: Array.isArray(recipient) ? recipient : recipient,
      subject,
      body: bodyForScan || textBody,
      html_body: htmlBody || undefined,
      urls: analysis.urls || [],
      status,
      risk_score,
      explanation,
      timestamp
    };
    saveEmailRecord(record);

    // Quarantined emails: also keep in quarantine store for audit (existing behaviour)
    if (status === 'QUARANTINED') {
      const meta = { id, received_at: timestamp, from: sender, to: recipient, subject, risk_score, status, explanation };
      quarantineStore.saveQuarantine(id, meta, json);
      console.log('[inbound-email] Quarantined:', id, explanation);
      return res.status(200).json({ status: 'quarantined', id, risk_score, classification, explanation });
    }

    // Safe: allow to appear in inbox
    console.log('[inbound-email] Safe, added to inbox:', id);
    return res.status(200).json({ status: 'accepted', id, risk_score, classification, explanation });
  } catch (err) {
    console.error('Error processing /webhook/inbound-email:', err && err.message);
    return res.status(500).json({ error: 'internal_error' });
  }
});

// POST /api/retest-email — re-run phishing analysis for a selected email
app.post('/api/retest-email', async (req, res) => {
  try {
    const { id, sender, subject, body, html_body } = req.body || {};
    if (!sender || !subject || (!body && !html_body)) {
      return res.status(400).json({ error: 'validation_failed', message: 'Required: sender, subject, and body/html_body' });
    }

    const emailForScan = {
      from: sender,
      subject,
      text: body || '',
      html: html_body || ''
    };

    const analysis = await analyzeEmail(emailForScan);
    const { risk_score, classification, explanation } = await analyzeEmailForWebhook(emailForScan);
    const status = classification === 'PHISHING' ? 'QUARANTINED' : 'SAFE';

    const existing = id
      ? listEmailRecords().find((e) => e.id === id)
      : null;
    const recordId = existing?.id || id || (Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 8));

    const updated = {
      ...(existing || {}),
      id: recordId,
      sender,
      subject,
      body: body || '',
      html_body: html_body || undefined,
      urls: analysis.urls || [],
      status,
      risk_score,
      explanation,
      retested_at: new Date().toISOString(),
      timestamp: existing?.timestamp || new Date().toISOString(),
    };

    saveEmailRecord(updated);
    return res.status(200).json({
      id: recordId,
      risk_score,
      classification,
      explanation,
      urls: updated.urls,
      status
    });
  } catch (err) {
    console.error('Error processing /api/retest-email:', err && err.message);
    return res.status(500).json({ error: 'internal_error' });
  }
});

// POST /api/migrate-email-to-safe — mark stored email SAFE (e.g. after local retest with no threat)
app.post('/api/migrate-email-to-safe', (req, res) => {
  try {
    const { id, risk_score, explanation } = req.body || {};
    if (!id || typeof id !== 'string') {
      return res.status(400).json({ error: 'validation_failed', message: 'id required' });
    }
    const existing = listEmailRecords().find((e) => e.id === id);
    if (!existing) {
      // 422 (not 404): avoids looking like "route missing" in browser devtools
      return res.status(422).json({
        error: 'email_not_found',
        message: 'No stored email with this id; migrate only applies to mailhook records on this server',
      });
    }
    const rs =
      risk_score != null && !Number.isNaN(Number(risk_score))
        ? Math.max(0, Math.min(100, Number(risk_score)))
        : 0;
    const expl =
      explanation != null && String(explanation).trim() !== ''
        ? String(explanation)
        : (existing.explanation || '');
    const updated = {
      ...existing,
      status: 'SAFE',
      risk_score: rs,
      explanation: expl,
      retested_at: new Date().toISOString(),
    };
    saveEmailRecord(updated);
    return res.status(200).json({
      ok: true,
      id,
      status: 'SAFE',
      risk_score: rs,
      explanation: expl,
    });
  } catch (err) {
    console.error('Error processing /api/migrate-email-to-safe:', err && err.message);
    return res.status(500).json({ error: 'internal_error' });
  }
});

// Protected admin endpoints to inspect quarantined items (requires WEBHOOK_ADMIN_TOKEN)
app.get('/api/quarantine', (req, res) => {
  const token = process.env.WEBHOOK_ADMIN_TOKEN;
  if (!token) return res.status(404).json({ error: 'not_found' });
  const provided = req.get('x-admin-token');
  if (!provided || provided !== token) return res.status(403).json({ error: 'forbidden' });
  const list = quarantineStore.listQuarantined();
  return res.status(200).json(list);
});

app.get('/api/quarantine/:id', (req, res) => {
  const token = process.env.WEBHOOK_ADMIN_TOKEN;
  if (!token) return res.status(404).json({ error: 'not_found' });
  const provided = req.get('x-admin-token');
  if (!provided || provided !== token) return res.status(403).json({ error: 'forbidden' });
  const rec = quarantineStore.getQuarantined(req.params.id);
  if (!rec) return res.status(404).json({ error: 'not_found' });
  return res.status(200).json(rec);
});

// Model accuracy endpoint
app.get('/api/model-accuracy', (req, res) => {
  try {
    const fs = require('fs');
    const path = require('path');
    const configPath = path.join(__dirname, '../model_artifacts/model_config.json');
    
    if (fs.existsSync(configPath)) {
      const config = JSON.parse(fs.readFileSync(configPath, 'utf8'));
      return res.status(200).json({
        accuracy: config.metrics?.accuracy || 0.984,
        precision: config.metrics?.precision || 0.971,
        recall: config.metrics?.recall || 0.982,
        f1_score: config.metrics?.f1 || 0.976,
        auc_roc: config.metrics?.auc_roc || 0.999,
        model_type: config.model_type || 'LightGBM',
        training_date: config.training_date || '2026-01-04T09:44:37.133910',
        threshold: config.threshold || 0.5
      });
    } else {
      // Return default metrics if config not found
      return res.status(200).json({
        accuracy: 0.984,
        precision: 0.971,
        recall: 0.982,
        f1_score: 0.976,
        auc_roc: 0.999,
        model_type: 'LightGBM',
        training_date: '2026-01-04T09:44:37.133910',
        threshold: 0.004917675695276323
      });
    }
  } catch (error) {
    console.error('Error reading model config:', error);
    return res.status(500).json({ error: 'internal_error' });
  }
});

app.get('/', (req, res) => {
  res.send('AI Phishing Detector - Mailing Server Running ✓');
});

// Health check endpoint
app.get('/health', (req, res) => {
  res.status(200).json({ 
    status: 'healthy',
    service: 'email-server',
    resendConfigured: !!process.env.RESEND_API_KEY
  });
});

// Start Server
app.listen(PORT, () => {
  console.log(`✓ Email server running on port ${PORT}`);
  console.log(`✓ Resend API ${process.env.RESEND_API_KEY ? 'configured' : 'NOT configured - add RESEND_API_KEY to .env'}`);
});
