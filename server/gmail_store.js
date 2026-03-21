/**
 * gmail_store.js
 * Local JSON-file storage for Gmail emails.
 * 
 * Data lives at: server/data/gmail_emails.json
 * Schema per record mirrors parseGmailMessage output, plus:
 *   - risk_score, classification, explanation  (from phishing scanner)
 *   - synced_at
 */

const fs   = require('fs');
const path = require('path');

const DATA_DIR  = path.join(__dirname, 'data');
const STORE_FILE = path.join(DATA_DIR, 'gmail_emails.json');

// ─── Ensure data directory exists ────────────────────────────────────────────

function ensureDir() {
  if (!fs.existsSync(DATA_DIR)) fs.mkdirSync(DATA_DIR, { recursive: true });
}

// ─── Read / Write helpers ─────────────────────────────────────────────────────

function readAll() {
  ensureDir();
  if (!fs.existsSync(STORE_FILE)) return [];
  try {
    return JSON.parse(fs.readFileSync(STORE_FILE, 'utf8'));
  } catch (e) {
    console.error('[gmail_store] Parse error, resetting store:', e.message);
    return [];
  }
}

function writeAll(emails) {
  ensureDir();
  fs.writeFileSync(STORE_FILE, JSON.stringify(emails, null, 2), 'utf8');
}

// ─── Public API ───────────────────────────────────────────────────────────────

/**
 * Upsert a single email record.
 * If an email with the same id already exists it is overwritten.
 */
function upsertEmail(record) {
  const all = readAll();
  const idx = all.findIndex((e) => e.id === record.id);
  const entry = { ...record, synced_at: new Date().toISOString() };
  if (idx >= 0) {
    all[idx] = entry;
  } else {
    all.unshift(entry); // newest first
  }
  writeAll(all);
}

/**
 * Returns all stored emails, sorted newest-first.
 * Optional filters: userEmail, classification, isUnread, limit.
 */
function listEmails({ userEmail, classification, isUnread, limit } = {}) {
  let all = readAll();

  if (userEmail)      all = all.filter((e) => e.userEmail === userEmail);
  if (classification) all = all.filter((e) => e.classification === classification);
  if (isUnread !== undefined) all = all.filter((e) => e.isUnread === isUnread);

  // Sort newest first (by date header falling back to synced_at)
  all.sort((a, b) => {
    const da = new Date(a.date || a.synced_at).getTime();
    const db = new Date(b.date || b.synced_at).getTime();
    return db - da;
  });

  if (limit) all = all.slice(0, limit);
  return all;
}

/**
 * Returns a single email by Gmail message ID.
 */
function getEmail(id) {
  return readAll().find((e) => e.id === id) || null;
}

/**
 * Mark email as read/unread locally.
 */
function setRead(id, isRead) {
  const all = readAll();
  const idx = all.findIndex((e) => e.id === id);
  if (idx >= 0) {
    all[idx].isUnread = !isRead;
    writeAll(all);
    return true;
  }
  return false;
}

/**
 * Delete email by ID.
 */
function deleteEmail(id) {
  const all = readAll().filter((e) => e.id !== id);
  writeAll(all);
}

/**
 * Stats: total / safe / phishing / unread counts per userEmail.
 */
function statsForUser(userEmail) {
  const emails = listEmails({ userEmail });
  return {
    total:    emails.length,
    safe:     emails.filter((e) => e.classification !== 'PHISHING').length,
    phishing: emails.filter((e) => e.classification === 'PHISHING').length,
    unread:   emails.filter((e) => e.isUnread).length,
  };
}

module.exports = { upsertEmail, listEmails, getEmail, setRead, deleteEmail, statsForUser };
