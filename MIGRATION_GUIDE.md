# Migration Guide: Old to New Email System

## Files to Remove (Outdated)

The following old files should be **deleted or archived** as they conflict with the new multi-provider system:

```
DELETE:
├── lib/services/email_fetch_service.dart         ← Use mail_unified_manager instead
├── lib/services/tflite_inference_service.dart    ← Use phishing_scanner_service instead
├── lib/services/explainability_service.dart      ← Use explainability_service (new location)
├── lib/services/gmail_auth_service.dart          ← Use google_auth_service instead
├── lib/services/gmail_watch_service.dart         ← Use gmail_api_service instead
└── lib/database/local_db.dart                    ← Rewrite using updated schema
```

## Reason for Removal

**Old System**: Single-provider (Gmail only) with hardcoded models
- `email_fetch_service.dart`: Gmail-specific fetching
- `tflite_inference_service.dart`: Expects old EmailMessage model (`.text`, `.fromDomain`)
- `explainability_service.dart`: Duplicate of new service (different location)
- `gmail_auth_service.dart`: Replaced by `google_auth_service.dart` in new auth layer

**New System**: Multi-provider (Gmail, Outlook, Yahoo, Custom IMAP) with modular architecture
- `mail_unified_manager.dart`: Orchestrates all providers transparently
- `phishing_scanner_service.dart`: Provider-agnostic scanning
- New `explainability_service.dart` in security layer
- New `google_auth_service.dart` in auth layer with improved token management

---

## Migration Checklist

- [ ] **Backup old code**: Archive to `_deprecated/` folder
- [ ] **Delete old files**: Remove from lib/services/ and lib/database/
- [ ] **Update imports**: Any references to old services
- [ ] **Run**: `flutter pub get` to verify no errors
- [ ] **Test**: Gmail authentication with new GoogleAuthService

---

## Old Code → New Code Mapping

### Email Fetching

**Old**:
```dart
// lib/services/email_fetch_service.dart
final emails = await EmailFetchService.instance.fetchEmails();
```

**New**:
```dart
// lib/services/mail/mail_unified_manager.dart
final manager = MailUnifiedManager.instance;
await manager.fetchInbox(maxResults: 20);
final emails = manager.getInboxEmails();
// Or use stream:
manager.getInboxStream().listen((emails) { ... });
```

### Phishing Scanning

**Old**:
```dart
// lib/services/tflite_inference_service.dart
final isPhishing = await TfliteInferenceService.instance.predictEmail(email);
```

**New**:
```dart
// lib/services/security/phishing_scanner_service.dart
final result = await PhishingScannerService.instance.scanEmail(email);
final isPhishing = result.isPhishing;
final confidence = result.confidence;
final reasons = result.suspiciousIndicators;
```

### Explanations

**Old**:
```dart
// lib/services/explainability_service.dart (old location)
final explanation = ExplainabilityService.instance.explain(email);
```

**New**:
```dart
// lib/services/security/explainability_service.dart (new location)
final explanation = ExplainabilityService.instance.explainScanResult(
  email,
  scanResult,
);
```

### Gmail Authentication

**Old**:
```dart
// lib/services/gmail_auth_service.dart
await GmailAuthService.instance.authenticate();
```

**New**:
```dart
// lib/services/auth/google_auth_service.dart
await GoogleAuthService.instance.authenticateUser();
// Or check if already authenticated:
final isSignedIn = await GoogleAuthService.instance.isSignedIn();
```

---

## Database Schema Update

### Old Schema
```sql
CREATE TABLE emails (
  id TEXT PRIMARY KEY,
  sender TEXT,
  fromDomain TEXT,
  subject TEXT,
  text TEXT,
  urls TEXT,
  label TEXT,
  receivedAt TIMESTAMP
);
```

### New Schema

> Note: LocalDB (native) schema version **bumped to 3** to include `emails` table used by the secure gateway. Ensure mobile apps run migration logic on upgrade.

```sql
CREATE TABLE emails (
  id TEXT PRIMARY KEY,
  sender TEXT NOT NULL,
  subject TEXT,
  body TEXT,                   -- nullable; store only when needed (quarantine)
  status TEXT NOT NULL DEFAULT 'SAFE', -- 'SAFE' or 'QUARANTINED'
  risk_score REAL,             -- 0.0 - 1.0
  explanation TEXT,            -- brief reason for quarantine
  raw_payload TEXT,            -- optional raw JSON (store only for quarantined items; consider encrypting)
  received_at TIMESTAMP,
  scanned_at TIMESTAMP
);

-- Example migration SQL (SQLite)
-- 1) Create new table
-- 2) Backfill from existing sources if available

-- CREATE TABLE emails (...same as above...);

-- Backfill example (if you had a `scans` table and messages stored there):
-- INSERT INTO emails (id, sender, subject, body, status, risk_score, explanation, scanned_at)
-- SELECT id, sender, subject, message, CASE WHEN is_phishing = 1 THEN 'QUARANTINED' ELSE 'SAFE' END, probability, explanation, scanned_at FROM scans;

-- Privacy note: prefer to keep `body` nullable and only persist raw payloads for quarantined messages; encrypt `raw_payload` at rest in production.

CREATE TABLE scan_results (
  id TEXT PRIMARY KEY,
  email_id TEXT,
  is_phishing BOOLEAN,
  confidence REAL,
  indicators TEXT,         -- JSON array
  reasoning TEXT,
  scanned_at TIMESTAMP,
  FOREIGN KEY(email_id) REFERENCES emails(id)
);
```

---

## Step-by-Step Migration Process

### 1. Backup Old Code
```bash
mkdir lib/services/_deprecated
mv lib/services/email_fetch_service.dart lib/services/_deprecated/
mv lib/services/tflite_inference_service.dart lib/services/_deprecated/
mv lib/services/explainability_service.dart lib/services/_deprecated/
mv lib/services/gmail_auth_service.dart lib/services/_deprecated/
mv lib/services/gmail_watch_service.dart lib/services/_deprecated/
mv lib/database/local_db.dart lib/database/_deprecated_local_db.dart
```

### 2. Verify New Files Exist
```
lib/services/
├── auth/
│   ├── google_auth_service.dart        ✅
│   ├── microsoft_auth_service.dart     ✅
│   └── generic_imap_auth_service.dart  ✅
├── mail/
│   ├── gmail_api_service.dart          ✅
│   ├── outlook_graph_service.dart      ✅
│   ├── generic_imap_service.dart       ✅
│   ├── yahoo_imap_service.dart         ✅
│   └── mail_unified_manager.dart       ✅
└── security/
    ├── phishing_scanner_service.dart   ✅
    ├── url_analysis_service.dart       ✅
    └── explainability_service.dart     ✅
```

### 3. Update App Entry Point

**Old**:
```dart
// main.dart
await GmailAuthService.instance.authenticate();
final emails = await EmailFetchService.instance.fetchEmails();
```

**New**:
```dart
// main.dart
final manager = MailUnifiedManager.instance;
await manager.fetchInbox(maxResults: 20);
manager.getInboxStream().listen((emails) {
  setState(() => _emails = emails);
});
```

### 4. Update UI Screens

**Old**:
```dart
// screens/url_analysis_screen.dart
// Uses old services
```

**New** - Create based on QUICKSTART.md:
```dart
// screens/inbox_screen.dart
// Uses MailUnifiedManager
// screens/email_detail_screen.dart
// Uses ExplainabilityService
```

### 5. Run Tests

```bash
# Check for errors
flutter analyze

# Run build
flutter pub get
flutter build apk --debug

# Test on device
flutter run
```

---

## Handling Old Database Data

If you have existing email data in the old schema:

### Export Old Data
```dart
// Query old database
final oldDb = await database.getDatabase();
final oldEmails = await oldDb.query('emails');

// Convert to new format
final newEmails = oldEmails.map((row) {
  return {
    'id': row['id'],
    'provider': 'gmail',  // Assume all old data is Gmail
    'provider_message_id': row['id'],
    'from_email': row['sender'],
    'subject': row['subject'],
    'body_plain': row['text'],
    'body_html': null,
    'date': row['receivedAt'],
    'snippet': row['text']?.substring(0, 100),
    'urls': row['urls'],
    'labels': [row['label']],
    'is_read': false,
    'is_starred': false,
  };
}).toList();

// Insert into new database
for (final email in newEmails) {
  await newDb.insert('emails', email);
}
```

### Or: Start Fresh
Simply delete old database and start syncing with new system:
```dart
// In app initialization
await database.deleteDatabase();
// All new emails will sync with new schema
```

---

## Common Migration Issues

### Issue 1: Old services still imported
**Error**: `Could not find 'email_fetch_service'`
**Solution**: Replace all imports with new service equivalents

### Issue 2: EmailMessage model mismatch
**Error**: `The getter 'text' isn't defined for the type 'EmailMessage'`
**Solution**: Use `bodyPlain` instead of `text`, `from` instead of `sender`

### Issue 3: Database schema errors
**Error**: `table emails has no column named 'text'`
**Solution**: Migrate to new schema using export/import or start fresh

### Issue 4: Compilation errors after deletion
**Error**: Multiple "undefined reference" errors
**Solution**: `flutter clean` then `flutter pub get`

---

## Verification Checklist

After migration, verify:

- [ ] `flutter analyze` shows no errors
- [ ] `flutter pub get` succeeds
- [ ] `flutter build apk --debug` builds successfully
- [ ] App starts without crashes
- [ ] Gmail authentication works
- [ ] Emails load and display
- [ ] Phishing scanning runs
- [ ] Explanations display correctly
- [ ] Database operations work
- [ ] No references to old services remain

---

## Rollback Plan

If issues arise:

```bash
# Restore from backup
mv lib/services/_deprecated/* lib/services/
mv lib/database/_deprecated_local_db.dart lib/database/local_db.dart

# Or restore from git
git checkout -- lib/
```

---

## Success Criteria

Migration is complete when:
1. All old files are removed/archived
2. No compilation errors
3. New services working
4. App runs without crashes
5. Gmail integration functional
6. Phishing scanning operational

---

**Next Steps After Migration**:
1. Implement Outlook support (MSAL)
2. Implement Yahoo support (IMAP)
3. Add more UI screens
4. Integrate TFLite model
5. Deploy to test users

---

**Questions?** Refer to IMPLEMENTATION_GUIDE.md or QUICKSTART.md
