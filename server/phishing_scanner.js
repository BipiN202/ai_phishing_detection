// Lightweight server-side phishing scanner (heuristic implementation)
// Privacy-first: avoid storing full email bodies unless quarantined and needed for investigation.
// This module exports `analyzeEmail(email)` and `analyzeEmailForWebhook(email)`.
//
// ML integration: Replace the heuristic logic in analyzeEmail() with a call to your trained model
// (e.g. load model from model_artifacts/, run inference on combined subject+body text, map output
// to risk_score 0-100 and classification SAFE|PHISHING). Keep the same return shape for compatibility.

const url = require('url');

const SUSPICIOUS_WORDS = [
  'verify', 'password', 'bank', 'account', 'ssn', 'social security', 'urgent', 'confirm', 'update', 'click', 'login', 'reset'
];

const SUSPICIOUS_TLDS = ['.tk', '.ml', '.ga', '.cf', '.gq'];

function extractUrlsFromText(text) {
  if (!text) return [];
  const urlRegex = /https?:\/\/[\w\-\.\/%\?=&:#]+/gi;
  return text.match(urlRegex) || [];
}

function domainFromUrl(u) {
  try {
    const p = new url.URL(u);
    return p.hostname.toLowerCase();
  } catch (e) {
    return null;
  }
}

function containsSuspiciousWord(text) {
  if (!text) return [];
  const lowered = text.toLowerCase();
  return SUSPICIOUS_WORDS.filter(w => lowered.includes(w));
}

function urlIndicators(urls) {
  const indicators = [];
  for (const u of urls) {
    const d = domainFromUrl(u);
    if (!d) continue;
    if (/\d+\.\d+\.\d+\.\d+/.test(d)) indicators.push({ type: 'ip_in_url', value: u });
    for (const tld of SUSPICIOUS_TLDS) {
      if (d.endsWith(tld)) indicators.push({ type: 'suspicious_tld', value: d });
    }
    if (/[-*_]{2,}/.test(d)) indicators.push({ type: 'oddball_domain', value: d });
  }
  return indicators;
}

function scoreFromIndicators(indicators, keywords) {
  let score = 0;
  score += Math.min(0.6, indicators.length * 0.2);
  score += Math.min(0.4, (keywords.length || 0) * 0.15);
  return Math.min(1, score);
}

function analyzeEmail(email) {
  // email: { from, to, subject, text, html }
  const subject = email.subject || '';
  const text = (email.text || '') + '\n' + (email.html ? email.html.replace(/<[^>]*>/g, ' ') : '');
  const combined = (subject + '\n' + text).slice(0, 20000); // cap analysis size

  const keywords = containsSuspiciousWord(combined);
  const urls = extractUrlsFromText(combined);
  const urlInds = urlIndicators(urls);

  const indicators = [];
  if (keywords.length) indicators.push({ type: 'keywords', value: keywords });
  if (urls.length) indicators.push({ type: 'urls', value: urls.slice(0, 10) });
  indicators.push(...urlInds);

  const score = scoreFromIndicators(urlInds, keywords);

  let risk = 'safe';
  if (score >= 0.6) risk = 'phishing';
  else if (score >= 0.25) risk = 'suspicious';

  const isPhishing = risk === 'phishing' || risk === 'suspicious';

  let reason = 'No obvious phishing indicators found.';
  if (isPhishing) {
    reason = `Detected ${keywords.length} suspicious keyword(s) and ${urls.length} URL(s).`;
  }

  return {
    isPhishing,
    risk,
    score,
    reason,
    indicators
  };
}

/**
 * Returns webhook-friendly result: risk_score (0-100), classification (SAFE | PHISHING), explanation.
 * Uses existing heuristic analysis; can be replaced by ML model integration later.
 * @param {Object} email - { subject, text?, html? }
 * @returns {{ risk_score: number, classification: 'SAFE'|'PHISHING', explanation: string }}
 */
function analyzeEmailForWebhook(email) {
  const analysis = analyzeEmail(email);
  const risk_score = Math.round((analysis.score || 0) * 100);
  const classification = analysis.isPhishing ? 'PHISHING' : 'SAFE';
  const explanation = analysis.reason || 'No analysis explanation available.';
  return { risk_score, classification, explanation };
}

module.exports = { analyzeEmail, analyzeEmailForWebhook };
