// Enhanced Phishing Scanner with ML Integration
// Features: Typosquatting detection, urgency patterns, brand impersonation, ML model integration

const url = require('url');
const fs = require('fs');
const path = require('path');
const axios = require('axios');
const { analyzeURLs } = require('./link_checker_agent');

// Load brand database
const BRAND_DATABASE_PATH = path.join(__dirname, 'brand_database.json');
let BRAND_DATABASE = {};
try {
  BRAND_DATABASE = JSON.parse(fs.readFileSync(BRAND_DATABASE_PATH, 'utf8'));
} catch (e) {
  console.warn('Brand database not found, typosquatting detection disabled');
}

// ML Service configuration
const ML_SERVICE_URL = process.env.ML_SERVICE_URL || 'http://localhost:5000';
const ML_SERVICE_TIMEOUT = 3000; // 3 seconds timeout

// Enhanced suspicious patterns
const SUSPICIOUS_WORDS = [
  'verify', 'password', 'bank', 'account', 'ssn', 'social security', 'urgent', 'confirm', 
  'update', 'click', 'login', 'reset', 'suspended', 'locked', 'unusual activity'
];

const URGENCY_PATTERNS = [
  /within\s+\d+\s+(hour|minute|day)s?/i,
  /immediately|urgent|asap|right now/i,
  /act now|action required|respond now/i,
  /expire|expir(ed|ing)|suspension/i,
  /limited time|time.sensitive/i,
  /failure to (act|respond|verify)/i
];

const THREAT_PATTERNS = [
  /account (will be )?(suspend|clos|lock|terminat)/i,
  /lose access|permanent(ly)? (clos|delet)/i,
  /legal action|court|lawsuit/i,
  /unauthorized (access|activity|transaction)/i,
  /suspended|temporarily suspended|suspension/i
];

const SUSPICIOUS_TLDS = ['.tk', '.ml', '.ga', '.cf', '.gq', '.xyz', '.top', '.work', '.click', '.link'];

/**
 * Calculate Levenshtein distance between two strings
 */
function levenshteinDistance(str1, str2) {
  const matrix = [];
  
  for (let i = 0; i <= str2.length; i++) {
    matrix[i] = [i];
  }
  
  for (let j = 0; j <= str1.length; j++) {
    matrix[0][j] = j;
  }
  
  for (let i = 1; i <= str2.length; i++) {
    for (let j = 1; j <= str1.length; j++) {
      if (str2.charAt(i - 1) === str1.charAt(j - 1)) {
        matrix[i][j] = matrix[i - 1][j - 1];
      } else {
        matrix[i][j] = Math.min(
          matrix[i - 1][j - 1] + 1,
          matrix[i][j - 1] + 1,
          matrix[i - 1][j] + 1
        );
      }
    }
  }
  
  return matrix[str2.length][str1.length];
}

/**
 * Check for homoglyph substitutions (visual similarity attacks)
 */
function checkHomoglyphs(domain) {
  const homoglyphs = {
    'l': ['I', '1', '|'],
    'o': ['0', 'O'],
    'm': ['rn'],
    'w': ['vv'],
    'g': ['q'],
    'b': ['d'],
    'i': ['l', '1']
  };
  
  for (const [char, substitutes] of Object.entries(homoglyphs)) {
    for (const sub of substitutes) {
      if (domain.includes(sub)) {
        return { detected: true, char, substitute: sub };
      }
    }
  }
  
  return { detected: false };
}

/**
 * Check for typosquatting against known brands
 */
function checkTyposquatting(domain) {
  if (!domain) return { isTyposquatting: false };
  
  const domainLower = domain.toLowerCase();
  
  for (const [brand, data] of Object.entries(BRAND_DATABASE)) {
    // Check if domain exactly matches known typos
    for (const typo of data.common_typos || []) {
      if (domainLower.includes(typo)) {
        return {
          isTyposquatting: true,
          brand,
          reason: `Contains known typo: ${typo}`,
          severity: 'high'
        };
      }
    }
    
    // Check Levenshtein distance against legitimate domains
    for (const legit of data.legitimate_domains || []) {
      const distance = levenshteinDistance(domainLower, legit);
      const threshold = Math.max(2, Math.floor(legit.length * 0.2)); // 20% difference
      
      if (distance > 0 && distance <= threshold) {
        return {
          isTyposquatting: true,
          brand,
          reason: `Similar to ${legit} (distance: ${distance})`,
          severity: distance <= 2 ? 'high' : 'medium'
        };
      }
    }
    
    // Check for homoglyph attacks
    const homoglyphCheck = checkHomoglyphs(domainLower);
    if (homoglyphCheck.detected) {
      for (const legit of data.legitimate_domains || []) {
        if (domainLower.replace(homoglyphCheck.substitute, homoglyphCheck.char) === legit) {
          return {
            isTyposquatting: true,
            brand,
            reason: `Homoglyph attack: '${homoglyphCheck.substitute}' instead of '${homoglyphCheck.char}'`,
            severity: 'high'
          };
        }
      }
    }
  }
  
  return { isTyposquatting: false };
}

/**
 * True if any extracted URL host matches this brand's real domains (e.g. github.com link in body).
 * Stops false positives when the only "mention" of a brand comes from a legitimate share link.
 */
function urlListTouchesLegitimateBrandDomain(urls, legitimateDomains) {
  if (!legitimateDomains || legitimateDomains.length === 0) return false;
  for (const urlStr of urls) {
    const domain = domainFromUrl(urlStr);
    if (!domain) continue;
    if (legitimateDomains.some(d => domain === d || domain.endsWith('.' + d))) {
      return true;
    }
  }
  return false;
}

/**
 * Check for brand impersonation
 */
function checkBrandImpersonation(text, senderEmail, urls) {
  const impersonations = [];
  const textLower = text.toLowerCase();
  
  for (const [brand, data] of Object.entries(BRAND_DATABASE)) {
    // Check if email mentions brand
    const mentionsBrand = data.brand_keywords.some(keyword => textLower.includes(keyword));
    
    if (mentionsBrand) {
      // Check if sender domain matches brand
      const senderDomain = senderEmail?.split('@')[1]?.toLowerCase();
      const isLegitSender = data.legitimate_domains.some(d => 
        senderDomain === d || senderDomain?.endsWith('.' + d)
      );
      
      const hasRealBrandLink = urlListTouchesLegitimateBrandDomain(urls, data.legitimate_domains);

      // Do not flag "mentions PayPal but sender is gmail" when body only cites the brand via a real paypal.com link
      if (!isLegitSender && !hasRealBrandLink) {
        impersonations.push({
          brand,
          reason: `Mentions ${brand} but sender domain is ${senderDomain}`,
          severity: 'high'
        });
      }
      
      // Check if URLs match brand
      for (const urlStr of urls) {
        const domain = domainFromUrl(urlStr);
        if (domain) {
          const isLegitUrl = data.legitimate_domains.some(d => 
            domain === d || domain.endsWith('.' + d)
          );
          
          if (!isLegitUrl) {
            impersonations.push({
              brand,
              reason: `Mentions ${brand} but links to ${domain}`,
              severity: 'high'
            });
          }
        }
      }
    }
  }
  
  return impersonations;
}

/**
 * Detect urgency and threat language
 */
function detectUrgencyThreats(text) {
  const urgencyMatches = [];
  const threatMatches = [];
  
  for (const pattern of URGENCY_PATTERNS) {
    const match = text.match(pattern);
    if (match) urgencyMatches.push(match[0]);
  }
  
  for (const pattern of THREAT_PATTERNS) {
    const match = text.match(pattern);
    if (match) threatMatches.push(match[0]);
  }
  
  return {
    urgencyScore: Math.min(1, urgencyMatches.length * 0.3),
    threatScore: Math.min(1, threatMatches.length * 0.4),
    urgencyMatches,
    threatMatches
  };
}

function extractUrlsFromText(text) {
  if (!text) return [];
  const urlRegex = /(https?:\/\/[^\s]+)/gi;
  return text.match(urlRegex) || [];
}

function extractUrlsFromHtml(html) {
  if (!html) return [];
  const hrefRegex = /href=["']([^"']+)["']/gi;
  const matches = [];
  let match;
  while ((match = hrefRegex.exec(html)) !== null) {
    matches.push(match[1]);
  }
  return matches;
}

function domainFromUrl(u) {
  try {
    const p = new url.URL(u);
    return p.hostname.toLowerCase();
  } catch (e) {
    return null;
  }
}

/**
 * Call ML service for prediction
 */
async function callMLService(text) {
  try {
    const response = await axios.post(
      `${ML_SERVICE_URL}/predict`,
      { text },
      { timeout: ML_SERVICE_TIMEOUT }
    );
    
    return {
      success: true,
      risk_score: response.data.risk_score,
      classification: response.data.classification,
      probability: response.data.probability,
      confidence: response.data.confidence
    };
  } catch (error) {
    console.warn('ML service unavailable, using heuristics only:', error.message);
    return { success: false };
  }
}

/**
 * Enhanced email analysis with ML and advanced heuristics
 */
async function analyzeEmail(email) {
  const subject = email.subject || '';
  const text = (email.text || '') + '\n' + (email.html ? email.html.replace(/<[^>]*>/g, ' ') : '');
  const combined = (subject + '\n' + text).slice(0, 20000);
  
  // Extract URLs
  const textUrls = extractUrlsFromText(combined);
  const htmlUrls = email.html ? extractUrlsFromHtml(email.html) : [];
  const allUrls = [...new Set([...textUrls, ...htmlUrls])];
  const topUrls = allUrls.slice(0, 5); // keep real-time performance predictable
  
  // Urgency and threat detection
  const urgencyThreats = detectUrgencyThreats(combined);
  
  // Typosquatting detection
  const typosquattingResults = [];
  for (const urlStr of allUrls) {
    const domain = domainFromUrl(urlStr);
    if (domain) {
      const typoCheck = checkTyposquatting(domain);
      if (typoCheck.isTyposquatting) {
        typosquattingResults.push({ domain, ...typoCheck });
      }
    }
  }
  
  // Brand impersonation
  const impersonations = checkBrandImpersonation(combined, email.from, allUrls);

  // Deep URL analysis (domain/IP/SSL/reputation); fail-open to avoid blocking mail flow.
  let urlAnalysis = [];
  try {
    urlAnalysis = await analyzeURLs(topUrls);
  } catch (e) {
    console.warn('URL deep analysis failed:', e.message);
  }
  
  // Calculate heuristic score
  let heuristicScore = 0;
  
  // Typosquatting is a strong indicator
  if (typosquattingResults.length > 0) {
    heuristicScore += 0.5;
  }
  
  // Brand impersonation
  if (impersonations.length > 0) {
    heuristicScore += 0.4;
  }
  
  // Urgency and threats
  heuristicScore += urgencyThreats.urgencyScore * 0.3;
  heuristicScore += urgencyThreats.threatScore * 0.4;

  // URL risk contributes, but does not dominate alone (helps avoid false positives).
  const maxUrlRisk = urlAnalysis.length > 0
    ? Math.max(...urlAnalysis.map(u => Number(u.risk_score || 0)))
    : 0;
  const riskyUrlCount = urlAnalysis.filter(u => Number(u.risk_score || 0) >= 40).length;
  if (maxUrlRisk >= 70) heuristicScore += 0.30;
  else if (maxUrlRisk >= 40) heuristicScore += 0.15;
  if (riskyUrlCount >= 2) heuristicScore += 0.10;
  
  heuristicScore = Math.min(1, heuristicScore);
  
  // Try ML service
  const mlResult = await callMLService(combined);
  
  // Combine scores: use maximum of ML and heuristic
  let finalScore = heuristicScore;
  let source = 'heuristic';
  
  if (mlResult.success) {
    const mlScore = mlResult.risk_score / 100;
    finalScore = Math.max(mlScore, heuristicScore);
    source = mlScore > heuristicScore ? 'ml' : 'heuristic';
  }
  
  // Classification
  let risk = 'safe';
  if (finalScore >= 0.6) risk = 'phishing';
  else if (finalScore >= 0.25) risk = 'suspicious';
  
  const isPhishing = risk === 'phishing' || risk === 'suspicious';
  
  // Build explanation
  let reason = 'No obvious phishing indicators found.';
  if (isPhishing) {
    const reasons = [];
    if (typosquattingResults.length > 0) {
      reasons.push(`Typosquatting detected: ${typosquattingResults[0].reason}`);
    }
    if (impersonations.length > 0) {
      reasons.push(`Brand impersonation: ${impersonations[0].reason}`);
    }
    if (urgencyThreats.urgencyMatches.length > 0) {
      reasons.push(`Urgency tactics: "${urgencyThreats.urgencyMatches[0]}"`);
    }
    if (urgencyThreats.threatMatches.length > 0) {
      reasons.push(`Threat language: "${urgencyThreats.threatMatches[0]}"`);
    }
    if (mlResult.success && source === 'ml') {
      reasons.push(`ML model confidence: ${(mlResult.probability * 100).toFixed(1)}%`);
    }
    if (urlAnalysis.length > 0 && maxUrlRisk >= 40) {
      const firstRisky = urlAnalysis.find(u => Number(u.risk_score || 0) >= 40);
      if (firstRisky) {
        const indicator = (firstRisky.indicators && firstRisky.indicators[0]) || 'suspicious_url_pattern';
        reasons.push(`URL risk ${firstRisky.risk_score}/100 (${indicator})`);
      }
    }
    
    reason = reasons.join('; ');
  }
  
  return {
    isPhishing,
    risk,
    score: finalScore,
    reason,
    urls: allUrls,
    url_analysis: urlAnalysis,
    url_risk_max: maxUrlRisk,
    typosquatting: typosquattingResults,
    impersonations,
    urgency: urgencyThreats,
    ml_result: mlResult.success ? mlResult : null,
    detection_source: source
  };
}

/**
 * Webhook-friendly analysis
 */
async function analyzeEmailForWebhook(email) {
  const analysis = await analyzeEmail(email);
  const risk_score = Math.round((analysis.score || 0) * 100);
  const classification = analysis.isPhishing ? 'PHISHING' : 'SAFE';
  
  return {
    risk_score,
    classification,
    explanation: analysis.reason || 'No analysis explanation available.',
    urls: analysis.urls || [],
    url_analysis: analysis.url_analysis || [],
    url_risk_max: analysis.url_risk_max || 0,
    typosquatting: analysis.typosquatting || [],
    impersonations: analysis.impersonations || [],
    detection_source: analysis.detection_source
  };
}

module.exports = { analyzeEmail, analyzeEmailForWebhook };
