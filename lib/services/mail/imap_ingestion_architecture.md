# Secure IMAP Ingestion Architecture (Phase 2)

## Overview
This document outlines the architectural design for a **provider-agnostic, privacy-preserving IMAP ingestion layer**. This system enables the application to fetch emails directly from supported providers (Gmail, Outlook, Yahoo) using standard protocols, while strictly adhering to security and privacy constraints.

**Client ID**: `2a3567cd-1358-41de-8d2b-a2a49083f299` (Azure App Registration)

## Core Principles
1.  **Read-Only Access**: The system requests minimal scopes (`IMAP.Read`, `Mail.Read`) and never attempts to write, send, or delete emails unless explicitly user-directed.
2.  **No Credential Storage**: Passwords are **never** handled or stored. OAuth 2.0 is mandatory for major providers.
3.  **Local Processing**: Fetched data is processed entirely on the device (Local AI). No content is sent to the cloud.
4.  **Ephemeral Storage**: Ingested emails are transient states for scanning. Persistence is strictly local (SQLite) and user-managed.

## Authentication Flow (OAuth 2.0)
We utilize a unified authentication interface to abstract provider differences.

```mermaid
sequenceDiagram
    participant User
    participant App
    participant AuthProvider (Google/Microsoft)
    participant IMAPService

    User->>App: Initiate Scan (Connect Account)
    App->>AuthProvider: Request Authorization Code (Scope: Mail.Read)
    AuthProvider-->>User: Prompt for Consent
    User->>AuthProvider: Grant Access
    AuthProvider-->>App: Return Auth Code
    App->>AuthProvider: Exchange Code for Access Token (+ Refresh Token)
    AuthProvider-->>App: Return Tokens
    App->>App: Securely Store Tokens (FlutterSecureStorage)
    App->>IMAPService: Initialize with Access Token (XOAUTH2)
    IMAPService->>App: Connection Ready
```

**Key Security Controls:**
-   **Token Storage**: Tokens must be stored in the device's secure enclave (Keychain/Keystore) via `flutter_secure_storage`.
-   **Scope Minimization**:
    -   Google: `https://mail.google.com/` (Restricted) or granular `gmail.readonly`.
    -   Microsoft: `Mail.Read` (Graph API) or `IMAP.AccessAsUser.All`.

## Ingestion Pipeline

The ingestion process is designed to be "pull-on-demand" rather than "always-sync".

### 1. Connection Strategy
-   **Protocol**: IMAP over SSL/TLS (Port 993).
-   **Auth Mechanism**: `XOAUTH2` (SASL mechanism using Access Token).
-   **Fallback**: If OAuth fails, prompt user to re-authenticate. Do not fallback to Basic Auth for OAuth providers.

### 2. Fetching Strategy (Data Minimization)
When a scan is initiated:
1.  **Select Inbox**: `SELECT INBOX`
2.  **Fetch Metadata**: `FETCH 1:* (UID FLAGS INTERNALDATE BODYSTRUCTURE)`
    -   *Filter*: Retrieve only messages newer than the last scan timestamp.
3.  **Fetch Content**: `FETCH <UID> (BODY.PEEK[TEXT] BODY.PEEK[HEADER.FIELDS (FROM SUBJECT DATE)])`
    -   **PEEK**: Critical. Ensures the email is **not** marked as read on the server.
    -   **Partial Fetch**: We do NOT fetch attachments unless they are small text/html parts. We strictly avoid fetching large binaries to save bandwidth and reduce surface area.

### 3. Normalization (The Adapter Pattern)
Raw IMAP results are converted into the internal `EmailMessage` model.

```dart
// Abstract Adapter Interface
abstract class EmailAdapter {
  EmailMessage normalize(dynamic rawMessage);
}

// Outlook Graph API Implementation
class OutlookGraphAdapter implements EmailAdapter { ... }

// Generic IMAP Implementation
class ImapAdapter implements EmailAdapter { ... }
```

### 4. Sanitization
Before any processing:
-   **HTML Stripping**: Convert HTML body to plain text for NLP models.
-   **Link Extraction**: Parse hrefs and text URLs into the `urls` list.
-   **PII Redaction (Optional)**: If future analytics are enabled (opt-in), PII (names, phone numbers) must be masked locally.

## Architecture Guidelines

### Component Diagram

```
[UI Layer] <--> [UnifiedMailManager]
                      |
        +-------------+-------------+
        |                           |
[OAuthAuthService]          [IngestionLayer]
(Manages Tokens)            (Fetches Data)
        |                           |
        |                  +--------+--------+
        |                  |                 |
  [SecureStorage]    [DirectIMAP]    [GraphAPI/GmailAPI]
                     (Generic)       (Provider Optimized)
```

### Error Handling
-   **Token Expiry**: Automatically attempt to refresh token. If refresh fails, throw `AuthException` to trigger UI re-login prompt.
-   **Network Timeout**: Implement exponential backoff for retries.
-   **Rate Limiting**: Respect provider quotas (e.g., Gmail's bandwidth limits).

## Future Proofing
-   **JMAP Support**: Architecture should allow plugging in a JMAP adapter (JSON Meta Application Protocol) as it gains adoption.
-   **Background Fetch**: If requested, strictly use platform background tasks (WorkManager/BGAppRefresh) to fetch headers only, verifying "Important" flags before full storage.
