# Google OAuth Web Flow Fix

- [x] Modify backend `/auth/google/result` to send `window.opener.postMessage` when authenticated successfully or on error.
- [x] Ensure the message format matches what Flutter web expects (`success|||email` or `error|||reason`).
- [x] Restart backend server if needed (it is running via `npm start`, which might be `nodemon` or need a restart).

# Local System Enhancement (Option 2)
- [x] Write a python script to train a `Sequential` Dense / LSTM model using `spam_assassin.csv` and export it to TFLite format. 
- [x] Include a tokenizer/vocabulary generation step to export `vocab.txt` alongside `phishing_model.tflite`.
- [x] Move the newly trained `phishing_model.tflite` and `vocab.txt` to the Flutter app's `assets/` directory.
- [x] Port the Advanced Heuristics from `server/phishing_scanner.js` into `lib/services/security/phishing_scanner_service.dart`. This includes Typosquatting (Levenshtein distance), Homoglyph attacks, Brand Impersonation, and Threat/Urgency keyword scores.
