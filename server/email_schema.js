/**
 * Email data model (schema) for inbound email processing.
 * Used by POST /webhook/inbound-email. Storage is file-based; can be replaced
 * with a database (e.g. SQLite/Postgres) by implementing the same record shape.
 *
 * Schema:
 *   id          - string, unique identifier
 *   sender      - string, from address
 *   recipient   - string or array, to address(es)
 *   subject     - string
 *   body        - string, plain text (combined or primary body)
 *   html_body   - string (optional)
 *   urls        - array of strings, extracted URLs/links from email
 *   status      - 'SAFE' | 'QUARANTINED'
 *   risk_score  - number 0-100
 *   explanation - string, reason from phishing analysis
 *   timestamp   - ISO 8601 string
 */

const fs = require('fs');
const path = require('path');

const EMAILS_DIR = path.join(__dirname, '..', 'data', 'emails');

function ensureDir() {
  fs.mkdirSync(EMAILS_DIR, { recursive: true });
}

/**
 * Save one email record to storage (file-based; one JSON file per email).
 * @param {Object} record - { id, sender, recipient, subject, body, html_body?, urls?, status, risk_score, explanation, timestamp }
 */
function saveEmailRecord(record) {
  ensureDir();
  const filePath = path.join(EMAILS_DIR, `${record.id}.json`);
  fs.writeFileSync(filePath, JSON.stringify(record, null, 2), { encoding: 'utf8' });
}

/**
 * List all stored email records (for inbox/display; filter by status in caller).
 */
function listEmailRecords() {
  ensureDir();
  const files = fs.readdirSync(EMAILS_DIR).filter(f => f.endsWith('.json'));
  return files.map(f => {
    try {
      return JSON.parse(fs.readFileSync(path.join(EMAILS_DIR, f), 'utf8'));
    } catch (e) {
      return null;
    }
  }).filter(Boolean);
}

module.exports = {
  saveEmailRecord,
  listEmailRecords
};
