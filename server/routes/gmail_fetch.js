/**
 * Gmail Email Fetch Routes
 *
 * Endpoints:
 *   GET  /api/gmail/inbox              → Locally-stored Gmail emails (no live API call)
 *   GET  /api/gmail/message/:id        → Fetch single full message (live or cached)
 *   POST /api/gmail/sync               → Pull latest N emails from Gmail, store + scan
 *   GET  /api/gmail/stats              → Counts (total / safe / phishing / unread)
 *   PATCH /api/gmail/message/:id/read  → Mark email read/unread locally
 *   POST /api/gmail/pubsub/push        → Pub/Sub push webhook (real-time notifications)
 */

const express = require('express');
const router  = express.Router();
const { getGmailClient } = require('./auth_google');
const gmailStore          = require('../gmail_store');
const { analyzeEmailForWebhook } = require('../phishing_scanner');

// ─── Helper: Parse Gmail Message into Clean Object ────────────────────────────

function parseGmailMessage(msg, userEmail) {
  const headers   = msg.payload?.headers || [];
  const getHeader = (name) =>
    headers.find((h) => h.name.toLowerCase() === name.toLowerCase())?.value || '';

  // Recursive body extractor
  function extractBody(payload) {
    let plain = '';
    let html  = '';

    if (payload.body?.data) {
      const decoded = Buffer.from(payload.body.data, 'base64url').toString('utf-8');
      if (payload.mimeType === 'text/plain') plain = decoded;
      else if (payload.mimeType === 'text/html') html = decoded;
    }

    if (payload.parts) {
      for (const part of payload.parts) {
        const sub = extractBody(part);
        plain = plain || sub.plain;
        html  = html  || sub.html;
      }
    }

    return { plain, html };
  }

  const { plain, html } = extractBody(msg.payload || {});

  // Extract URLs
  const urlRegex = /https?:\/\/[^\s"'<>)]+/gi;
  const urls = [...new Set((plain + html).match(urlRegex) || [])];

  // Extract attachments metadata
  const attachments = [];
  function findAttachments(parts) {
    if (!parts) return;
    for (const part of parts) {
      if (part.filename && part.body?.attachmentId) {
        attachments.push({
          filename:     part.filename,
          mimeType:     part.mimeType,
          size:         part.body.size,
          attachmentId: part.body.attachmentId,
        });
      }
      if (part.parts) findAttachments(part.parts);
    }
  }
  findAttachments(msg.payload?.parts);

  return {
    id:        msg.id,
    threadId:  msg.threadId,
    userEmail: userEmail || '',
    provider:  'gmail',
    from:      getHeader('From'),
    to:        getHeader('To'),
    cc:        getHeader('Cc'),
    subject:   getHeader('Subject') || '(No Subject)',
    date:      getHeader('Date'),
    snippet:   msg.snippet || '',
    bodyPlain: plain,
    bodyHtml:  html,
    urls,
    attachments,
    labels:    msg.labelIds || [],
    isUnread:  (msg.labelIds || []).includes('UNREAD'),
    isStarred: (msg.labelIds || []).includes('STARRED'),
  };
}

// ─── Helper: Analyse + Store One Email ───────────────────────────────────────

async function analyseAndStore(parsedEmail) {
  const emailForScan = {
    from:    parsedEmail.from,
    subject: parsedEmail.subject,
    text:    parsedEmail.bodyPlain,
    html:    parsedEmail.bodyHtml,
  };

  let risk_score = 0, classification = 'SAFE', explanation = '';
  try {
    const result = analyzeEmailForWebhook(emailForScan);
    risk_score     = result.risk_score;
    classification = result.classification;
    explanation    = result.explanation;
  } catch (e) {
    console.error('[gmail_fetch] Analysis error:', e.message);
  }

  const record = {
    ...parsedEmail,
    risk_score,
    classification,
    explanation,
  };

  gmailStore.upsertEmail(record);
  return record;
}

// ─── Routes ───────────────────────────────────────────────────────────────────

/**
 * GET /api/gmail/inbox
 * Returns locally-stored Gmail emails (fast, no live API call).
 * Query: email, classification (SAFE|PHISHING), unread (true|false), limit
 */
router.get('/inbox', (req, res) => {
  const userEmail      = req.query.email || req.session?.userEmail;
  const classification = req.query.classification || null;
  const limit          = req.query.limit ? parseInt(req.query.limit) : undefined;
  const isUnread       = req.query.unread === 'true'  ? true
                       : req.query.unread === 'false' ? false
                       : undefined;

  if (!userEmail) {
    return res.status(401).json({ error: 'not_authenticated', message: 'Please sign in with Google first. Visit /auth/google' });
  }

  try {
    const emails = gmailStore.listEmails({ userEmail, classification, isUnread, limit });
    res.json({ emails, total: emails.length });
  } catch (err) {
    console.error('[gmail_fetch] inbox error:', err.message);
    res.status(500).json({ error: 'inbox_failed', message: err.message });
  }
});

/**
 * POST /api/gmail/sync
 * Pulls latest emails from Gmail API, analyses for phishing, stores locally.
 * Body (JSON): { email?, maxResults? }
 */
router.post('/sync', async (req, res) => {
  const userEmail   = req.body?.email   || req.session?.userEmail;
  const maxResults  = parseInt(req.body?.maxResults || 30);

  if (!userEmail) {
    return res.status(401).json({ error: 'not_authenticated' });
  }

  try {
    const gmail = await getGmailClient(userEmail);

    // 1. List message IDs
    const listResp = await gmail.users.messages.list({
      userId:     'me',
      labelIds:   ['INBOX'],
      maxResults,
    });

    const items = listResp.data.messages || [];
    if (items.length === 0) {
      return res.json({ synced: 0, message: 'No new emails found' });
    }

    // 2. Fetch full content in parallel (capped at 10 parallel)
    const BATCH = 10;
    let synced = 0;
    for (let i = 0; i < items.length; i += BATCH) {
      const batch = items.slice(i, i + BATCH);
      await Promise.all(
        batch.map(async (m) => {
          // Skip if already stored unless forced
          if (!req.body?.force && gmailStore.getEmail(m.id)) {
            synced++;
            return;
          }
          try {
            const resp = await gmail.users.messages.get({ userId: 'me', id: m.id, format: 'full' });
            const parsed = parseGmailMessage(resp.data, userEmail);
            await analyseAndStore(parsed);
            synced++;
          } catch (e) {
            console.error(`[gmail_fetch] Error fetching ${m.id}:`, e.message);
          }
        })
      );
    }

    console.log(`[gmail_fetch] Sync complete: ${synced} emails for ${userEmail}`);
    res.json({ synced, message: `Synced ${synced} emails successfully` });

  } catch (err) {
    console.error('[gmail_fetch] sync error:', err.message);
    if (err.message.includes('not authenticated')) {
      return res.status(401).json({ error: 'not_authenticated', message: err.message });
    }
    res.status(500).json({ error: 'sync_failed', message: err.message });
  }
});

/**
 * GET /api/gmail/message/:id?email=user@gmail.com
 * Returns a single email — from local store first, falls back to live API.
 */
router.get('/message/:id', async (req, res) => {
  const userEmail = req.query.email || req.session?.userEmail;
  if (!userEmail) return res.status(401).json({ error: 'not_authenticated' });

  // Try local store
  const cached = gmailStore.getEmail(req.params.id);
  if (cached) return res.json(cached);

  // Fall back to live Gmail API
  try {
    const gmail  = await getGmailClient(userEmail);
    const resp   = await gmail.users.messages.get({ userId: 'me', id: req.params.id, format: 'full' });
    const parsed = parseGmailMessage(resp.data, userEmail);
    const record = await analyseAndStore(parsed);
    res.json(record);
  } catch (err) {
    console.error('[gmail_fetch] message fetch error:', err.message);
    res.status(500).json({ error: 'message_fetch_failed', message: err.message });
  }
});

/**
 * GET /api/gmail/stats?email=user@gmail.com
 * Returns email counts per classification.
 */
router.get('/stats', (req, res) => {
  const userEmail = req.query.email || req.session?.userEmail;
  if (!userEmail) return res.status(401).json({ error: 'not_authenticated' });
  res.json(gmailStore.statsForUser(userEmail));
});

/**
 * PATCH /api/gmail/message/:id/read
 * Body: { isRead: true|false }
 */
router.patch('/message/:id/read', (req, res) => {
  const { isRead } = req.body;
  const ok = gmailStore.setRead(req.params.id, !!isRead);
  if (!ok) return res.status(404).json({ error: 'not_found' });
  res.json({ success: true });
});

/**
 * POST /api/gmail/pubsub/push
 * Google Cloud Pub/Sub push endpoint — receives real-time Gmail notifications.
 * Each message triggers a fetch + store + phishing scan of the new email.
 */
router.post('/pubsub/push', async (req, res) => {
  // Immediately acknowledge to Pub/Sub (within 10 seconds required)
  res.status(200).send('OK');

  try {
    const pubsubMsg = req.body?.message;
    if (!pubsubMsg?.data) return;

    const payload = JSON.parse(Buffer.from(pubsubMsg.data, 'base64').toString('utf-8'));
    const { emailAddress, historyId } = payload;

    if (!emailAddress || !historyId) return;

    console.log(`[gmail_fetch] Pub/Sub notification for ${emailAddress}, historyId: ${historyId}`);

    const gmail = await getGmailClient(emailAddress);

    // Fetch history to find new messages
    const storedHistoryId = gmailStore.listEmails({ userEmail: emailAddress, limit: 1 })[0]?.historyId;

    const histResp = await gmail.users.history.list({
      userId:         'me',
      startHistoryId: storedHistoryId || historyId,
      historyTypes:   ['messageAdded'],
    });

    const history = histResp.data.history || [];
    for (const item of history) {
      for (const added of item.messagesAdded || []) {
        try {
          const resp   = await gmail.users.messages.get({ userId: 'me', id: added.message.id, format: 'full' });
          const parsed = parseGmailMessage(resp.data, emailAddress);
          await analyseAndStore(parsed);
          console.log(`[gmail_fetch] Stored new email ${added.message.id} for ${emailAddress}`);
        } catch (e) {
          console.error('[gmail_fetch] Error processing Pub/Sub message:', e.message);
        }
      }
    }
  } catch (err) {
    console.error('[gmail_fetch] Pub/Sub push error:', err.message);
  }
});

module.exports = router;
