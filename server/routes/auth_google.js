/**
 * Google Gmail OAuth2 Authentication Routes
 * 
 * Endpoints:
 *   GET /auth/google          → Redirect user to Google consent screen
 *   GET /auth/google/callback → Handle OAuth callback, store tokens, redirect to app
 *   GET /auth/google/status   → Check if user is authenticated
 *   GET /auth/google/logout   → Clear session and tokens
 */

const express = require('express');
const { google } = require('googleapis');
const crypto = require('crypto');
const router = express.Router();

// ─── OAuth2 Client Setup ─────────────────────────────────────────────────────

const oauth2Client = new google.auth.OAuth2(
  process.env.GOOGLE_CLIENT_ID,
  process.env.GOOGLE_CLIENT_SECRET,
  process.env.GOOGLE_REDIRECT_URI || 'http://localhost:3000/auth/google/callback'
);

// Gmail scopes required for phishing detection (read-only is safest)
const GMAIL_SCOPES = [
  'https://www.googleapis.com/auth/gmail.readonly',
  'https://www.googleapis.com/auth/userinfo.email',
  'https://www.googleapis.com/auth/userinfo.profile',
];

// In-memory token store (production: use encrypted DB / sqlite)
const tokenStore = new Map(); // userEmail → { accessToken, refreshToken, expiry }

// ─── Encryption Helpers ───────────────────────────────────────────────────────

function getEncryptionKey() {
  const key = process.env.ENCRYPTION_KEY;
  if (!key || key.length < 64) {
    throw new Error('ENCRYPTION_KEY must be a 64-char hex string in .env');
  }
  return Buffer.from(key.slice(0, 64), 'hex');
}

function encryptToken(token) {
  try {
    const key = getEncryptionKey();
    const iv = crypto.randomBytes(16);
    const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
    let encrypted = cipher.update(token, 'utf8', 'hex');
    encrypted += cipher.final('hex');
    const authTag = cipher.getAuthTag();
    return JSON.stringify({
      iv: iv.toString('hex'),
      authTag: authTag.toString('hex'),
      encrypted,
    });
  } catch (e) {
    console.error('[auth_google] Encryption error:', e.message);
    return token; // fallback: store plain (not recommended for production)
  }
}

function decryptToken(encryptedData) {
  try {
    const key = getEncryptionKey();
    const { iv, authTag, encrypted } = JSON.parse(encryptedData);
    const decipher = crypto.createDecipheriv('aes-256-gcm', key, Buffer.from(iv, 'hex'));
    decipher.setAuthTag(Buffer.from(authTag, 'hex'));
    let decrypted = decipher.update(encrypted, 'hex', 'utf8');
    decrypted += decipher.final('utf8');
    return decrypted;
  } catch (e) {
    // If decryption fails, treat as plain token (migration fallback)
    return encryptedData;
  }
}

// ─── Routes ───────────────────────────────────────────────────────────────────

/**
 * GET /auth/google
 * Initiates OAuth2 flow — redirects user to Google consent screen
 */
router.get('/google', (req, res) => {
  const state = crypto.randomBytes(16).toString('hex'); // CSRF protection
  if (req.session) req.session.oauthState = state;

  const authUrl = oauth2Client.generateAuthUrl({
    access_type: 'offline',   // Request refresh token
    scope: GMAIL_SCOPES,
    prompt: 'consent',        // Always show consent to ensure refresh token
    state,
  });

  console.log('[auth_google] Redirecting to Google OAuth:', authUrl);
  res.redirect(authUrl);
});

/**
 * GET /auth/google/callback
 * Handles OAuth callback from Google after user grants permission
 */
router.get('/google/callback', async (req, res) => {
  const { code, state, error } = req.query;

  // Handle user denial
  if (error) {
    console.error('[auth_google] OAuth error:', error);
    return res.redirect('/auth/google/result?auth=failed&reason=' + encodeURIComponent(String(error)));
  }

  if (!code) {
    // IMPORTANT: never redirect back to this same callback URL without a `code`,
    // or you'll create an infinite redirect loop in the browser.
    return res.status(400).send(
      `<html><body style="font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;">
        <h2>Google sign-in failed</h2>
        <p><b>Reason:</b> missing authorization code (<code>no_code</code>).</p>
        <p>This usually happens when the callback URL is opened directly, or the OAuth redirect URI is misconfigured.</p>
        <p><a href="/auth/google">Try sign-in again</a></p>
      </body></html>`
    );
  }

  try {
    // Exchange authorization code for tokens
    const { tokens } = await oauth2Client.getToken(code);
    oauth2Client.setCredentials(tokens);

    // Get user info (email, name)
    const oauth2 = google.oauth2({ version: 'v2', auth: oauth2Client });
    const { data: userInfo } = await oauth2.userinfo.get();

    console.log('[auth_google] User authenticated:', userInfo.email);

    // Encrypt and store tokens in memory (replace with DB in production)
    const encryptedRefresh = tokens.refresh_token
      ? encryptToken(tokens.refresh_token)
      : null;

    tokenStore.set(userInfo.email, {
      accessToken: tokens.access_token,
      refreshToken: encryptedRefresh,
      expiry: tokens.expiry_date,
      userEmail: userInfo.email,
      userName: userInfo.name,
      userPicture: userInfo.picture,
    });

    // Store in session
    if (req.session) {
      req.session.userEmail = userInfo.email;
      req.session.userName = userInfo.name;
      req.session.isGoogleAuthenticated = true;
    }

    console.log('[auth_google] Tokens stored for:', userInfo.email);

    // ── Set up Gmail Watch (real-time Pub/Sub notifications) ─────────────────
    // Non-blocking — failure must NOT break the OAuth flow in local dev.
    setupGmailWatch(userInfo.email, tokens).catch((e) =>
      console.warn('[auth_google] Gmail Watch setup skipped (configure GCP_PUBSUB_TOPIC):', e.message)
    );

    // Redirect to a terminal result page (avoids callback redirect loops)
    res.redirect(`/auth/google/result?auth=success&email=${encodeURIComponent(userInfo.email)}`);

  } catch (err) {
    console.error('[auth_google] Token exchange error:', err.message);
    res.redirect('/auth/google/result?auth=failed&reason=token_exchange_failed');
  }
});

/**
 * GET /auth/google/result
 * Terminal page for OAuth outcomes (safe to refresh; no redirects).
 */
router.get('/google/result', (req, res) => {
  const auth = String(req.query.auth || '');
  const email = String(req.query.email || '');
  const reason = String(req.query.reason || '');

  const ok = auth === 'success';
  const title = ok ? 'Google sign-in successful' : 'Google sign-in failed';
  const details = ok
    ? `<p><b>Signed in as:</b> ${escapeHtml(email || '(unknown)')}</p>`
    : `<p><b>Reason:</b> <code>${escapeHtml(reason || 'unknown')}</code></p>`;

  res.status(ok ? 200 : 400).send(
    `<html>
      <head>
        <script>
          // Send message to opener window (the Flutter web app)
          if (window.opener) {
            console.log('Sending message to opener...');
            const message = '${ok ? 'success' : 'error'}|||${ok ? escapeHtml(email) : escapeHtml(reason)}';
            window.opener.postMessage(message, '*');
            // Try to close the window automatically
            setTimeout(() => window.close(), 1500);
          } else {
            console.error('window.opener is null, cannot postMessage!');
            // Fallback: If opener is null, we can try to broadcast via localStorage 
            // (assuming same origin flutter app on port 3000, rarely the case for flutter web)
            localStorage.setItem('oauth_message', '${Math.random()}: ${ok ? 'success' : 'error'}|||${ok ? escapeHtml(email) : escapeHtml(reason)}');
          }
        </script>
      </head>
      <body style="font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif; padding: 16px;">
        <h2>${title}</h2>
        ${details}
        <p>You can close this tab and return to the app.</p>
        <p><a href="/auth/google">Start again</a></p>
      </body>
    </html>`
  );
});

function escapeHtml(s) {
  return String(s)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#039;');
}

/**
 * GET /auth/google/status
 * Returns current authentication status + user info
 */
router.get('/google/status', (req, res) => {
  const email = req.session?.userEmail;
  if (!email || !tokenStore.has(email)) {
    return res.json({ authenticated: false });
  }
  const user = tokenStore.get(email);
  res.json({
    authenticated: true,
    email: user.userEmail,
    name: user.userName,
    picture: user.userPicture,
  });
});

/**
 * GET /auth/google/logout
 * Clears session and removes stored tokens
 */
router.get('/google/logout', (req, res) => {
  const email = req.session?.userEmail;
  if (email) {
    tokenStore.delete(email);
    console.log('[auth_google] Logged out:', email);
  }
  if (req.session) {
    req.session.destroy(() => {});
  }
  res.json({ success: true, message: 'Logged out successfully' });
});

// ─── Gmail Helper — Fetch Emails ─────────────────────────────────────────────

/**
 * Builds an authenticated Gmail client for the given user email
 */
async function getGmailClient(userEmail) {
  const stored = tokenStore.get(userEmail);
  if (!stored) throw new Error('User not authenticated. Please sign in with Google first.');

  const client = new google.auth.OAuth2(
    process.env.GOOGLE_CLIENT_ID,
    process.env.GOOGLE_CLIENT_SECRET,
    process.env.GOOGLE_REDIRECT_URI
  );

  // Set credentials — try access token first, use refresh if expired
  client.setCredentials({
    access_token: stored.accessToken,
    refresh_token: stored.refreshToken ? decryptToken(stored.refreshToken) : undefined,
    expiry_date: stored.expiry,
  });

  // Auto-refresh if token is expired
  client.on('tokens', (newTokens) => {
    if (newTokens.access_token) {
      stored.accessToken = newTokens.access_token;
      if (newTokens.expiry_date) stored.expiry = newTokens.expiry_date;
      tokenStore.set(userEmail, stored);
      console.log('[auth_google] Token refreshed for:', userEmail);
    }
  });

  return google.gmail({ version: 'v1', auth: client });
}

module.exports = router;
module.exports.getGmailClient = getGmailClient;
module.exports.tokenStore = tokenStore;

// ─── Gmail Watch API Helper ───────────────────────────────────────────────────

/**
 * Sets up (or renews) Gmail Watch API for the given user.
 * Requires GCP_PUBSUB_TOPIC env var, e.g.:
 *   GCP_PUBSUB_TOPIC=projects/YOUR_PROJECT_ID/topics/gmail-notifications
 *
 * The Gmail service account (gmail-api-push@system.gserviceaccount.com)
 * must have Pub/Sub Publisher role on that topic.
 */
async function setupGmailWatch(userEmail, tokens) {
  const pubsubTopic = process.env.GCP_PUBSUB_TOPIC;
  if (!pubsubTopic) {
    throw new Error('GCP_PUBSUB_TOPIC not set in .env — skipping Watch setup');
  }

  const client = new google.auth.OAuth2(
    process.env.GOOGLE_CLIENT_ID,
    process.env.GOOGLE_CLIENT_SECRET,
    process.env.GOOGLE_REDIRECT_URI
  );
  client.setCredentials({
    access_token:  tokens.access_token,
    refresh_token: tokens.refresh_token,
    expiry_date:   tokens.expiry_date,
  });

  const gmail = google.gmail({ version: 'v1', auth: client });
  const response = await gmail.users.watch({
    userId: 'me',
    requestBody: {
      topicName:         pubsubTopic,
      labelIds:          ['INBOX'],
      labelFilterAction: 'include',
    },
  });

  console.log(`[auth_google] Gmail Watch set up for ${userEmail}:`, {
    historyId:  response.data.historyId,
    expiration: new Date(parseInt(response.data.expiration)).toISOString(),
  });

  return response.data;
}

/**
 * GET /auth/google/watch/setup?email=user@gmail.com
 * Manually (re-)set up Gmail Watch for an already-authenticated user.
 */
router.get('/google/watch/setup', async (req, res) => {
  const userEmail = req.query.email || req.session?.userEmail;
  if (!userEmail) return res.status(401).json({ error: 'not_authenticated' });

  const stored = tokenStore.get(userEmail);
  if (!stored) return res.status(401).json({ error: 'not_authenticated', message: 'No token found. Please sign in again.' });

  const tokens = {
    access_token:  stored.accessToken,
    refresh_token: stored.refreshToken ? decryptToken(stored.refreshToken) : undefined,
    expiry_date:   stored.expiry,
  };

  try {
    const watchData = await setupGmailWatch(userEmail, tokens);
    res.json({ success: true, watch: watchData });
  } catch (err) {
    console.error('[auth_google] Watch setup error:', err.message);
    res.status(500).json({ error: 'watch_setup_failed', message: err.message });
  }
});

module.exports.setupGmailWatch = setupGmailWatch;
