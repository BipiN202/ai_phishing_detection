// Quarantine store helper - centralizes file operations for quarantined and inbound emails
// Privacy-first: only store raw payload for quarantined items. Metadata kept in JSON.

const fs = require('fs');
const path = require('path');

const QUARANTINE_DIR = path.join(__dirname, '..', 'data', 'quarantine');
const INBOUND_DIR = path.join(__dirname, '..', 'data', 'inbound');

function ensureDirs() {
  fs.mkdirSync(QUARANTINE_DIR, { recursive: true });
  fs.mkdirSync(INBOUND_DIR, { recursive: true });
}

function metaPathForId(id) {
  return path.join(QUARANTINE_DIR, `${id}.meta.json`);
}

function rawPathForId(id) {
  return path.join(QUARANTINE_DIR, `${id}.raw.json`);
}

function inboundMetaPathForId(id) {
  return path.join(INBOUND_DIR, `${id}.json`);
}

// Save a quarantined message: metadata + raw JSON (raw is optional but recommended for audits)
function saveQuarantine(id, meta, rawJson) {
  ensureDirs();
  const metaPath = metaPathForId(id);
  fs.writeFileSync(metaPath, JSON.stringify(meta, null, 2), { encoding: 'utf8' });
  if (rawJson) {
    const rawPath = rawPathForId(id);
    fs.writeFileSync(rawPath, JSON.stringify(rawJson, null, 2), { encoding: 'utf8' });
  }
}

// Save inbound accepted message metadata
function saveInboundMeta(id, meta) {
  ensureDirs();
  const metaPath = inboundMetaPathForId(id);
  fs.writeFileSync(metaPath, JSON.stringify(meta, null, 2), { encoding: 'utf8' });
}

// List quarantined items (returns array of metadata objects)
function listQuarantined() {
  ensureDirs();
  const files = fs.readdirSync(QUARANTINE_DIR).filter(f => f.endsWith('.meta.json'));
  const arr = files.map(f => {
    try {
      const raw = fs.readFileSync(path.join(QUARANTINE_DIR, f), 'utf8');
      return JSON.parse(raw);
    } catch (e) {
      return null;
    }
  }).filter(Boolean);
  return arr;
}

// Get specific quarantined record (meta + raw optional)
function getQuarantined(id) {
  ensureDirs();
  const metaP = metaPathForId(id);
  if (!fs.existsSync(metaP)) return null;
  const meta = JSON.parse(fs.readFileSync(metaP, 'utf8'));
  const rawP = rawPathForId(id);
  const raw = fs.existsSync(rawP) ? JSON.parse(fs.readFileSync(rawP, 'utf8')) : null;
  return { meta, raw };
}

module.exports = {
  saveQuarantine,
  saveInboundMeta,
  listQuarantined,
  getQuarantined
};
