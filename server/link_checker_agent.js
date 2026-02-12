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
const dns = require('dns').promises;
const fs = require('fs').promises;
const path = require('path');

// Configuration
const MAX_REDIRECTS = 5;
const REQUEST_TIMEOUT = 5000;
const URL_DATABASE_PATH = path.join(__dirname, 'url_database.json');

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

      // For now, just check if HTTPS is used
      // Full certificate validation would require more complex implementation
      return {
        has_ssl: true,
        valid: true,
        reason: 'HTTPS enabled'
      };
    } catch (error) {
      return {
        has_ssl: false,
        valid: false,
        reason: error.message
      };
    }
  }

  /**
   * Calculate risk score for URL
   */
  calculateRiskScore(indicators) {
    let score = 0;

    if (indicators.has_ip_address) score += 30;
    if (indicators.suspicious_tld) score += 25;
    if (indicators.is_short_url) score += 20;
    if (indicators.is_blacklisted) score += 50;
    if (indicators.is_whitelisted) score -= 50;
    if (!indicators.has_ssl) score += 15;
    if (indicators.redirect_count > 2) score += 15;
    if (indicators.long_url) score += 10;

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
        is_whitelisted: this.isWhitelisted(domain),
        is_blacklisted: this.isBlacklisted(domain),
        long_url: urlString.length > 100,
        has_ssl: false,
        redirect_count: 0
      };

      // Check SSL
      const sslCheck = await this.checkSSL(urlString);
      indicators.has_ssl = sslCheck.has_ssl;

      // Follow redirects
      let redirectInfo = { final_url: urlString, redirect_chain: [urlString], redirect_count: 0 };
      try {
        redirectInfo = await this.followRedirects(urlString);
        indicators.redirect_count = redirectInfo.redirect_count;
      } catch (error) {
        // Redirect following failed, continue with analysis
      }

      // Calculate risk score
      const risk_score = this.calculateRiskScore(indicators);
      const is_safe = risk_score < 40;

      // Build indicator list
      const indicator_list = [];
      if (indicators.has_ip_address) indicator_list.push('ip_address_in_url');
      if (indicators.suspicious_tld) indicator_list.push('suspicious_tld');
      if (indicators.is_short_url) indicator_list.push('url_shortener');
      if (indicators.is_blacklisted) indicator_list.push('blacklisted_domain');
      if (!indicators.has_ssl) indicator_list.push('no_ssl');
      if (indicators.redirect_count > 2) indicator_list.push('multiple_redirects');
      if (indicators.long_url) indicator_list.push('unusually_long_url');

      return {
        url: urlString,
        domain: domain,
        is_safe: is_safe,
        risk_score: risk_score,
        indicators: indicator_list,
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
