# Enhancing Local Phishing Detection

The user has selected Option 2: Keep the phishing detection completely offline in the Flutter app but make it as robust as the Node.js server. This involves two major components:

## 1. Train a Stronger TFLite Model
The current TFLite model in the app is weak. We will use the `spam_assassin.csv` dataset found in `data/` and the logic outlined in the provided Jupyter Notebooks to train a new TensorFlow model.
- Write a Python script (`model_training/train_tflite_model.py`) to parse `data/spam_assassin.csv`.
- Create a `Sequential` ML model (LSTM or Dense with Embedding) similar to the ones in `data/phishing-emails.ipynb`.
- Train the model on the dataset.
- Export the trained model to `phishing_model.tflite`.
- Generate the corresponding `vocab.txt` for the tokenization process.
- Copy both `phishing_model.tflite` and `vocab.txt` to the Flutter `assets/` folder, replacing the weak ones.

## 2. Port Advanced Heuristics to Flutter
The Flutter app's `PhishingScannerService.dart` currently only does basic keyword searches. The backend `phishing_scanner.js` does much more. We will port the following logic to Dart:
- **Typosquatting Check**: Implement the Levenshtein distance algorithm in Dart to check URLs against a list of legitimate brand domains.
- **Homoglyphs**: Add checks for visual similarity attacks (e.g. `l` vs `1`).
- **Brand Impersonation**: Check if the email mentions a known brand but the sender or embedded links point to a different domain.
- **Urgency and Threats**: Use Regex patterns to calculate urgency/threat scores just like the Node server.

By combining the improved offline ML model with the advanced heuristics, the Flutter app will correctly identify the user's test email as phishing without needing an internet connection.
