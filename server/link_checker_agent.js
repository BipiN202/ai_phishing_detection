// """
// Link Verification Agent for AI Phishing Detector
// Autonomous agent for comprehensive URL safety analysis

// Features:
// - URL extraction and validation
// - Redirect following (max 5 hops)
// - Domain reputation checking
// - SSL certificate validation
// - Integration with threat intelligence APIs (optional)
// """

const url = require('url');
const https = require('https');
const http = require('http');
const tls = require('tls');
const net = require('net');
const dns = require('dns').promises;
const fs = require('fs').promises;
const path = require('path');

// Configuration
const MAX_REDIRECTS = 5;
const REQUEST_TIMEOUT = 5000;
const URL_DATABASE_PATH = path.join(__dirname, 'url_database.json');
const DOMAIN_AGE_HIGH_RISK_DAYS = 30;
const DOMAIN_AGE_MEDIUM_RISK_DAYS = 180;

// Suspicious patterns
const SUSPICIOUS_TLDS = ['.tk', '.ml', '.ga', '.cf', '.gq', '.xyz', '.top', '.work', '.click', '.link'];
const URL_SHORTENERS = ['bit.ly', 'tinyurl.com', 't.co', 'ow.ly', 'goo.gl', 'short.link', 'is.gd', 'buff.ly'];
const TRUSTED_DOMAINS = ['google.com', 'microsoft.com', 'github.com', 'stackoverflow.com', 'amazon.com'];

class LinkVerificationAgent {
  constructor() {
    this.urlDatabase = null;
    this.loadDatabase();
  }

  async loadDatabase() {
    try {
      const data = await fs.readFile(URL_DATABASE_PATH, 'utf8');
      this.urlDatabase = JSON.parse(data);
    } catch (error) {
      // Initialize empty database if file doesn't exist
      this.urlDatabase = {
        whitelist: TRUSTED_DOMAINS,
        blacklist: [],
        last_updated: new Date().toISOString()
      };
      await this.saveDatabase();
    }
  }

  async saveDatabase() {
    try {
      await fs.writeFile(URL_DATABASE_PATH, JSON.stringify(this.urlDatabase, null, 2));
    } catch (error) {
      console.error('Error saving URL database:', error);
    }
  }

  /**
   * Extract domain from URL
   */
  extractDomain(urlString) {
    try {
      const parsed = new url.URL(urlString);
      return parsed.hostname.toLowerCase();
    } catch (error) {
      return null;
    }
  }

  /**
   * Check if URL contains IP address
   */
  hasIPAddress(urlString) {
    const ipPattern = /\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b/;
    return ipPattern.test(urlString);
  }

  isIPAddress(hostname) {
    return net.isIP(hostname) !== 0;
  }

  isPrivateIPv4(ip) {
    if (!ip || net.isIP(ip) !== 4) return false;
    const [a, b] = ip.split('.').map(Number);
    if (a === 10) return true;
    if (a === 172 && b >= 16 && b <= 31) return true;
    if (a === 192 && b === 168) return true;
    if (a === 127) return true;
    if (a === 169 && b === 254) return true;
    return false;
  }

  /**
   * Check if domain uses suspicious TLD
   */
  hasSuspiciousTLD(domain) {
    if (!domain) return false;
    return SUSPICIOUS_TLDS.some(tld => domain.endsWith(tld));
  }

  /**
   * Check if URL is a shortener
   */
  isShortURL(urlString) {
    return URL_SHORTENERS.some(shortener => urlString.includes(shortener));
  }

  hasObfuscation(urlString) {
    // Heuristic signals that usually indicate URL obfuscation tricks.
    const encodedCount = (urlString.match(/%[0-9a-fA-F]{2}/g) || []).length;
    return encodedCount >= 3 || /@/.test(urlString) || /xn--/i.test(urlString);
  }

  hasExcessiveSubdomains(domain) {
    if (!domain) return false;
    const parts = domain.split('.');
    // e.g. login.secure.bank.fake.com -> 5 labels
    return parts.length >= 5;
  }

  /**
   * Check if domain is in whitelist
   */
  isWhitelisted(domain) {
    if (!domain) return false;
    return this.urlDatabase.whitelist.some(trusted => 
      domain === trusted || domain.endsWith('.' + trusted)
    );
  }

  /**
   * Check if domain is in blacklist
   */
  isBlacklisted(domain) {
    if (!domain) return false;
    return this.urlDatabase.blacklist.some(blocked => 
      domain === blocked || domain.endsWith('.' + blocked)
    );
  }

  /**
   * Follow redirects and get final URL
   */
  async followRedirects(urlString, maxRedirects = MAX_REDIRECTS) {
    const redirectChain = [urlString];
    let currentUrl = urlString;
    let redirectCount = 0;

    while (redirectCount < maxRedirects) {
      try {
        const finalUrl = await this.makeRequest(currentUrl);
        
        if (finalUrl === currentUrl) {
          // No more redirects
          break;
        }

        redirectChain.push(finalUrl);
        currentUrl = finalUrl;
        redirectCount++;
      } catch (error) {
        break;
      }
    }

    return {
      final_url: currentUrl,
      redirect_chain: redirectChain,
      redirect_count: redirectCount
    };
  }

  /**
   * Make HTTP request and check for redirects
   */
  makeRequest(urlString) {
    return new Promise((resolve, reject) => {
      const parsedUrl = new url.URL(urlString);
      const protocol = parsedUrl.protocol === 'https:' ? https : http;

      const options = {
        method: 'HEAD',
        timeout: REQUEST_TIMEOUT,
        headers: {
          'User-Agent': 'Mozilla/5.0 (compatible; PhishingDetector/1.0)'
        }
      };

      const req = protocol.request(urlString, options, (res) => {
        if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location) {
          // Redirect detected
          const redirectUrl = new url.URL(res.headers.location, urlString).href;
          resolve(redirectUrl);
        } else {
          // No redirect
          resolve(urlString);
        }
      });

      req.on('error', (error) => {
        reject(error);
      });

      req.on('timeout', () => {
        req.destroy();
        reject(new Error('Request timeout'));
      });

      req.end();
    });
  }

  /**
   * Check SSL certificate
   */
  async checkSSL(urlString) {
    try {
      const parsedUrl = new url.URL(urlString);
      
      if (parsedUrl.protocol !== 'https:') {
        return {
          has_ssl: false,
          valid: false,
          reason: 'Not HTTPS'
        };
      }

      const certInfo = await new Promise((resolve, reject) => {
        const socket = tls.connect(
          {
            host: parsedUrl.hostname,
            port: 443,
            servername: parsedUrl.hostname,
            timeout: REQUEST_TIMEOUT,
            rejectUnauthorized: false
          },
          () => {
            try {
              const cert = socket.getPeerCertificate(true);
              socket.end();
              resolve(cert);
            } catch (e) {
              reject(e);
            }
          }
        );
        socket.on('error', reject);
        socket.on('timeout', () => {
          socket.destroy();
          reject(new Error('TLS handshake timeout'));
        });
      });

      const now = new Date();
      const validFrom = certInfo.valid_from ? new Date(certInfo.valid_from) : null;
      const validTo = certInfo.valid_to ? new Date(certInfo.valid_to) : null;
      const hasDates = validFrom instanceof Date && !isNaN(validFrom) && validTo instanceof Date && !isNaN(validTo);
      const dateValid = hasDates ? (now >= validFrom && now <= validTo) : false;
      const selfSigned = certInfo.issuerCertificate && certInfo.fingerprint256 &&
        certInfo.issuerCertificate.fingerprint256 === certInfo.fingerprint256;

      return {
        has_ssl: true,
        valid: dateValid && !selfSigned,
        self_signed: !!selfSigned,
        cert_subject: certInfo.subject || null,
        cert_issuer: certInfo.issuer || null,
        valid_from: certInfo.valid_from || null,
        valid_to: certInfo.valid_to || null,
        reason: dateValid ? (selfSigned ? 'Self-signed certificate' : 'Valid certificate') : 'Invalid/expired certificate'
      };
    } catch (error) {
      return {
        has_ssl: false,
        valid: false,
        self_signed: false,
        reason: error.message
      };
    }
  }

  async getDomainAgeDays(domain) {
    if (!domain || this.isIPAddress(domain)) return null;
    const rdapUrl = `https://rdap.org/domain/${encodeURIComponent(domain)}`;
    try {
      const payload = await new Promise((resolve, reject) => {
        const req = https.get(rdapUrl, { timeout: REQUEST_TIMEOUT, headers: { 'User-Agent': 'PhishingDetector/1.0' } }, (res) => {
          let data = '';
          res.on('data', (chunk) => { data += chunk; });
          res.on('end', () => {
            if (res.statusCode >= 200 && res.statusCode < 300) {
              try {
                resolve(JSON.parse(data));
              } catch (e) {
                reject(e);
              }
            } else {
              reject(new Error(`RDAP status ${res.statusCode}`));
            }
          });
        });
        req.on('error', reject);
        req.on('timeout', () => {
          req.destroy();
          reject(new Error('RDAP timeout'));
        });
      });

      const events = Array.isArray(payload.events) ? payload.events : [];
      const reg = events.find(e => /registration|registered/i.test(e.eventAction || ''));
      if (!reg || !reg.eventDate) return null;
      const regDate = new Date(reg.eventDate);
      if (isNaN(regDate)) return null;
      return Math.max(0, Math.floor((Date.now() - regDate.getTime()) / (1000 * 60 * 60 * 24)));
    } catch {
      return null;
    }
  }

  async lookupDnsSignals(domain) {
    if (!domain) return { resolved_ips: [], reverse_dns: [], reverse_dns_missing: true };
    try {
      const ips = await dns.resolve4(domain);
      const reverseNames = [];
      for (const ip of ips.slice(0, 2)) {
        try {
          const ptr = await dns.reverse(ip);
          reverseNames.push(...ptr);
        } catch (_) {
          // ignore reverse failures per IP
        }
      }
      return {
        resolved_ips: ips,
        reverse_dns: [...new Set(reverseNames)],
        reverse_dns_missing: reverseNames.length === 0
      };
    } catch {
      return { resolved_ips: [], reverse_dns: [], reverse_dns_missing: true };
    }
  }

  async checkSafeBrowsing(urlString) {
    const apiKey = process.env.GOOGLE_SAFE_BROWSING_API_KEY;
    if (!apiKey) return { checked: false, malicious: false };
    const endpoint = `https://safebrowsing.googleapis.com/v4/threatMatches:find?key=${apiKey}`;
    const body = JSON.stringify({
      client: { clientId: 'ai-phishing-detector', clientVersion: '1.0.0' },
      threatInfo: {
        threatTypes: ['MALWARE', 'SOCIAL_ENGINEERING', 'UNWANTED_SOFTWARE'],
        platformTypes: ['ANY_PLATFORM'],
        threatEntryTypes: ['URL'],
        threatEntries: [{ url: urlString }]
      }
    });

    try {
      const result = await new Promise((resolve, reject) => {
        const req = https.request(endpoint, { method: 'POST', timeout: REQUEST_TIMEOUT, headers: { 'Content-Type': 'application/json' } }, (res) => {
          let data = '';
          res.on('data', (chunk) => { data += chunk; });
          res.on('end', () => {
            if (res.statusCode >= 200 && res.statusCode < 300) {
              resolve(data ? JSON.parse(data) : {});
            } else {
              reject(new Error(`SafeBrowsing status ${res.statusCode}`));
            }
          });
        });
        req.on('error', reject);
        req.on('timeout', () => {
          req.destroy();
          reject(new Error('SafeBrowsing timeout'));
        });
        req.write(body);
        req.end();
      });

      return {
        checked: true,
        malicious: Array.isArray(result.matches) && result.matches.length > 0
      };
    } catch {
      return { checked: false, malicious: false };
    }
  }

  /**
   * Calculate risk score for URL
   */
  calculateRiskScore(indicators) {
    let score = 0;

    if (indicators.has_ip_address) score += 30;
    if (indicators.private_ip_url) score += 25;
    if (indicators.suspicious_tld) score += 25;
    if (indicators.is_short_url) score += 10;
    if (indicators.is_blacklisted) score += 50;
    if (indicators.is_whitelisted) score -= 60;
    if (!indicators.has_ssl) score += 15;
    if (indicators.ssl_invalid) score += 20;
    if (indicators.ssl_self_signed) score += 20;
    if (indicators.safe_browsing_malicious) score += 40;
    if (indicators.redirect_count > 2) score += 15;
    if (indicators.long_url) score += 10;
    if (indicators.obfuscated_url) score += 15;
    if (indicators.excessive_subdomains) score += 10;
    if (indicators.reverse_dns_missing) score += 8;
    if (indicators.domain_age_days !== null && indicators.domain_age_days < DOMAIN_AGE_HIGH_RISK_DAYS) score += 25;
    else if (indicators.domain_age_days !== null && indicators.domain_age_days < DOMAIN_AGE_MEDIUM_RISK_DAYS) score += 10;
    if (indicators.domain_dns_mismatch) score += 12;

    return Math.max(0, Math.min(100, score));
  }

  /**
   * Analyze a single URL
   */
  async analyzeURL(urlString) {
    try {
      const domain = this.extractDomain(urlString);
      
      // Basic checks
      const indicators = {
        has_ip_address: this.hasIPAddress(urlString),
        suspicious_tld: this.hasSuspiciousTLD(domain),
        is_short_url: this.isShortURL(urlString),
        obfuscated_url: this.hasObfuscation(urlString),
        excessive_subdomains: this.hasExcessiveSubdomains(domain),
        is_whitelisted: this.isWhitelisted(domain),
        is_blacklisted: this.isBlacklisted(domain),
        long_url: urlString.length > 100,
        has_ssl: false,
        ssl_invalid: false,
        ssl_self_signed: false,
        redirect_count: 0,
        domain_age_days: null,
        reverse_dns_missing: true,
        private_ip_url: false,
        domain_dns_mismatch: false,
        safe_browsing_malicious: false
      };

      // Check SSL
      const sslCheck = await this.checkSSL(urlString);
      indicators.has_ssl = sslCheck.has_ssl;
      indicators.ssl_invalid = sslCheck.has_ssl && !sslCheck.valid;
      indicators.ssl_self_signed = !!sslCheck.self_signed;

      // Follow redirects
      let redirectInfo = { final_url: urlString, redirect_chain: [urlString], redirect_count: 0 };
      try {
        redirectInfo = await this.followRedirects(urlString);
        indicators.redirect_count = redirectInfo.redirect_count;
      } catch (error) {
        // Redirect following failed, continue with analysis
      }

      // Domain age + DNS checks
      indicators.domain_age_days = await this.getDomainAgeDays(domain);
      const dnsSignals = await this.lookupDnsSignals(domain);
      indicators.reverse_dns_missing = dnsSignals.reverse_dns_missing;
      indicators.private_ip_url = dnsSignals.resolved_ips.some(ip => this.isPrivateIPv4(ip));

      // For raw-IP URLs, mismatch is obvious.
      if (domain && this.isIPAddress(domain)) {
        indicators.domain_dns_mismatch = true;
        indicators.private_ip_url = this.isPrivateIPv4(domain);
      }

      // Optional threat intel
      const safeBrowsing = await this.checkSafeBrowsing(redirectInfo.final_url || urlString);
      indicators.safe_browsing_malicious = safeBrowsing.malicious;

      // Calculate risk score
      const risk_score = this.calculateRiskScore(indicators);
      const is_safe = risk_score < 40;

      // Build indicator list
      const indicator_list = [];
      if (indicators.has_ip_address) indicator_list.push('ip_address_in_url');
      if (indicators.private_ip_url) indicator_list.push('private_ip_address');
      if (indicators.suspicious_tld) indicator_list.push('suspicious_tld');
      if (indicators.is_short_url) indicator_list.push('url_shortener');
      if (indicators.obfuscated_url) indicator_list.push('url_obfuscation');
      if (indicators.excessive_subdomains) indicator_list.push('excessive_subdomains');
      if (indicators.is_blacklisted) indicator_list.push('blacklisted_domain');
      if (!indicators.has_ssl) indicator_list.push('no_ssl');
      if (indicators.ssl_invalid) indicator_list.push('invalid_ssl_certificate');
      if (indicators.ssl_self_signed) indicator_list.push('self_signed_certificate');
      if (indicators.redirect_count > 2) indicator_list.push('multiple_redirects');
      if (indicators.long_url) indicator_list.push('unusually_long_url');
      if (indicators.reverse_dns_missing) indicator_list.push('reverse_dns_missing');
      if (indicators.domain_dns_mismatch) indicator_list.push('domain_ip_mismatch');
      if (indicators.domain_age_days !== null && indicators.domain_age_days < DOMAIN_AGE_HIGH_RISK_DAYS) {
        indicator_list.push(`new_domain_${indicators.domain_age_days}d`);
      }
      if (indicators.safe_browsing_malicious) indicator_list.push('threat_intel_match');

      return {
        url: urlString,
        domain: domain,
        is_safe: is_safe,
        risk_score: risk_score,
        indicators: indicator_list,
        domain_age_days: indicators.domain_age_days,
        final_url: redirectInfo.final_url,
        redirect_chain: redirectInfo.redirect_chain,
        redirect_count: redirectInfo.redirect_count,
        has_ssl: indicators.has_ssl,
        analysis_timestamp: new Date().toISOString()
      };

    } catch (error) {
      return {
        url: urlString,
        is_safe: false,
        risk_score: 50,
        indicators: ['analysis_error'],
        error: error.message,
        analysis_timestamp: new Date().toISOString()
      };
    }
  }

  /**
   * Analyze multiple URLs
   */
  async analyzeURLs(urls) {
    const results = [];
    
    for (const url of urls) {
      const result = await this.analyzeURL(url);
      results.push(result);
    }

    return results;
  }

  /**
   * Add domain to blacklist
   */
  async addToBlacklist(domain) {
    if (!this.urlDatabase.blacklist.includes(domain)) {
      this.urlDatabase.blacklist.push(domain);
      this.urlDatabase.last_updated = new Date().toISOString();
      await this.saveDatabase();
    }
  }

  /**
   * Add domain to whitelist
   */
  async addToWhitelist(domain) {
    if (!this.urlDatabase.whitelist.includes(domain)) {
      this.urlDatabase.whitelist.push(domain);
      this.urlDatabase.last_updated = new Date().toISOString();
      await this.saveDatabase();
    }
  }
}

// Create singleton instance
const linkVerificationAgent = new LinkVerificationAgent();

module.exports = {
  LinkVerificationAgent,
  linkVerificationAgent,
  analyzeURL: (url) => linkVerificationAgent.analyzeURL(url),
  analyzeURLs: (urls) => linkVerificationAgent.analyzeURLs(urls)
};
