# AI Phishing Detector — Model Mathematics, Dataset & App Summary

## 1. AI Model Mathematics

### 1.1 Problem Formulation

- **Task:** Binary classification — label each email as **Safe (0)** or **Phishing (1)**.
- **Input:** Raw email text (subject + body, optionally HTML stripped).
- **Output:** Probability \( p \in [0, 1] \); decision via threshold (e.g. 0.5 or tuned threshold from `model_config.json`).

### 1.2 Feature Pipeline

**Step 1 — Hand-crafted (engineered) features**

From each email text the code extracts:

- **URL features:** `url_count`, `has_url`, `has_ip_url`, `has_suspicious_tld`, `has_short_url`, `url_length_avg`, `has_https` (regex-based).
- **Linguistic features:** `text_length`, `word_count`, `avg_word_length`, `uppercase_ratio`, `digit_ratio`, `special_char_ratio`, `exclamation_count`, `question_count`, keyword flags (urgent, financial, threat), `email_count`.
- **Structural features:** `has_html`, `has_form`, `has_script`, `has_iframe`, `line_count`.

These form a fixed-length numeric vector per email.

**Step 2 — TF-IDF (text → high-dimensional vector)**

- **TF-IDF** (Term Frequency–Inverse Document Frequency):
  - \( \text{tf}(t, d) = \text{freq}(t \text{ in } d) \) (or sublinear: \( 1 + \log \text{tf} \)).
  - \( \text{idf}(t) = \log \frac{N}{\text{df}(t)} \), where \( N \) = number of documents, \( \text{df}(t) \) = documents containing term \( t \).
  - Weight: \( w(t,d) = \text{tf}(t,d) \cdot \text{idf}(t) \).
- **Config:** `max_features=10000`, `ngram_range=(1,3)`, `min_df=2`, `max_df=0.95`, `sublinear_tf=True`.
- Output: sparse matrix of shape `(n_samples, 10000)`.

**Step 3 — Dimensionality reduction (SVD)**

- **Truncated SVD** (LSA-style): approximate the TF-IDF matrix \( X \approx U_k \Sigma_k V_k^T \) with \( k = 100 \) components.
- Each email is represented by a 100-dimensional vector (rows of \( U_k \Sigma_k \)).
- Reduces noise and size while keeping most variance (see `explained_variance_ratio_.sum()` in training logs).

**Step 4 — Combining and scaling**

- **Concatenation:** Final feature vector = [SVD 100-dim vector | engineered features].
- **StandardScaler:** Zero mean, unit variance: \( x' = (x - \mu) / \sigma \) per feature (fit on train, apply to val/test).

### 1.3 Model: Gradient Boosting (LightGBM / XGBoost / CatBoost)

- **LightGBM** (primary in production): Gradient Boosting Decision Trees (GBDT).
  - Additive model: \( \hat{y} = \sum_{t=1}^{T} f_t(x) \), each \( f_t \) is a small tree.
  - Trained by minimizing a loss (e.g. binary cross-entropy) with gradient descent in function space; each new tree fits the negative gradient (pseudo-residuals).
  - Key hyperparameters (from code/config): `n_estimators=300`, `learning_rate=0.05`, `num_leaves=31`, `max_depth=10`, `min_child_samples=20`, `subsample=0.8`, `colsample_bytree=0.8`.
- **Ensemble (training script):** Optional **XGBoost** and **CatBoost** trained on the same features; final score = weighted average of predicted probabilities, e.g.:
  - With CatBoost: \( p_{\text{ens}} = 0.35 \cdot p_{\text{lgb}} + 0.35 \cdot p_{\text{xgb}} + 0.30 \cdot p_{\text{cb}} \).
  - Without: \( p_{\text{ens}} = 0.5 \cdot p_{\text{lgb}} + 0.5 \cdot p_{\text{xgb}} \).
- **Production** currently uses a single **LightGBM** model (e.g. `best_lgb_model.pkl`) when the ML service is used; the Node server can also run without it using heuristics only.

### 1.4 Class Balancing (Training Only)

- **SMOTE** (Synthetic Minority Over-sampling): oversamples the minority class by generating synthetic examples along line segments between nearby minority samples in feature space. Used so that the training set is roughly balanced before fitting the trees.

### 1.5 Evaluation Metrics

- **Accuracy:** \( \frac{TP + TN}{TP + TN + FP + FN} \).
- **Precision:** \( \frac{TP}{TP + FP} \).
- **Recall:** \( \frac{TP}{TP + FN} \).
- **F1:** \( 2 \cdot \frac{\text{Precision} \cdot \text{Recall}}{\text{Precision} + \text{Recall}} \).
- **AUC-ROC:** Area under the curve of True Positive Rate vs False Positive Rate as the decision threshold varies (threshold-independent discriminative performance).

Stored in `model_artifacts/model_config.json` (e.g. accuracy ≈ 98.4%, precision/recall/F1 ≈ 97–98%, AUC-ROC ≈ 0.999).

### 1.6 Inference Path (Server-Side)

1. Email text → same **engineered features** (URL, linguistic, structural).
2. Text → **TF-IDF** (same vectorizer) → **SVD** (same transformer) → concatenate with engineered features → **StandardScaler**.
3. **LightGBM** (or ensemble in training) outputs probability.
4. Heuristic score (typosquatting, urgency, brand impersonation, etc.) is computed separately; final score = max(ML score, heuristic score). Classification: e.g. `risk = 'phishing'` if final score ≥ 0.6, `'suspicious'` if ≥ 0.25.

---

## 2. Dataset

### 2.1 Sources

- **Primary/processed:** `data/processed/combined_dataset.csv` (after running `collect_datasets.py`).
- **Fallback:** `data/spam_assassin.csv` if the combined dataset is missing.
- **Intended sources for combined dataset:**
  - **Kaggle Phishing Email Dataset** (~82,500 emails): [Kaggle - phishingemails](https://www.kaggle.com/datasets/subhajournal/phishingemails) (manual download, extract to `data/raw/kaggle_phishing/`).
  - **Enron Corpus:** legitimate emails (script/automated where available).
  - **SpamAssassin / other:** existing CSV with `text` and label columns.

### 2.2 Schema

- **Required columns:** `text` (email body/content), `target` (binary: 0 = Safe, 1 = Phishing).
- Labels may be derived from original columns (e.g. “phish”/“spam” in label → 1, else 0).

### 2.3 Preprocessing (in `collect_datasets.py`)

- Drop duplicates by `text`.
- Remove very short texts (e.g. length &lt; 50).
- Strip whitespace.
- Optionally balance classes; otherwise **SMOTE** is used during training to balance.

### 2.4 Train/Val/Test Split (in `advanced_train_model.py`)

- **Stratified** split so class ratios are preserved.
- 80% train+val, 20% test; then 85% train, 15% val of the 80%.
- Result: train, validation, and test sets with no overlap.

---

## 3. Overall App Summary

### 3.1 Purpose

**AI Phishing Detector** is a privacy-oriented, AI-assisted mobile (and cross-platform) app that helps users avoid phishing by scanning emails and flagging risky messages before they are opened.

### 3.2 High-Level Architecture

- **Flutter app (client):** UI, navigation, Gmail OAuth (e.g. WebView on Android/iOS), inbox views (safe vs hazard), scan-by-paste, history, settings, data analytics, model accuracy display.
- **Node.js server (backend):** REST API, session handling, Google OAuth routes (`/auth/google`, callback, status, logout), Gmail fetch, inbound webhook for email processing, quarantine listing.
- **Phishing analysis:** Implemented in the server:
  - **Heuristics:** URL/typosquatting (Levenshtein, homoglyphs, brand DB), urgency/threat regexes, brand impersonation.
  - **Optional ML:** Flask service (`ml_service.py`) loads LightGBM + TF-IDF + SVD + scaler, exposes a prediction endpoint; server calls it and merges ML score with heuristic score (e.g. max of the two).
- **Model artifacts:** Stored in `model_artifacts/` (e.g. `best_lgb_model.pkl`, `tfidf_vectorizer.pkl`, `svd_transformer.pkl`, `model_config.json`). Accuracy/precision/recall/F1/AUC and threshold are read from `model_config.json` and can be shown in the app.

### 3.3 Main User Flows

1. **Onboarding:** Splash → email provider selection → Google sign-in (OAuth) → account setup/dashboard.
2. **Inbox:** Emails fetched via server (Gmail API); classified as SAFE or QUARANTINED (phishing/suspicious). User sees **Safe Inbox** vs **Hazard Inbox** (or similar).
3. **Inbound webhook:** External mail can be POSTed to `/webhook/inbound-email`; server runs the same phishing pipeline, stores result, and either allows message to inbox (SAFE) or quarantines it (PHISHING).
4. **Manual scan:** User can paste content and trigger a scan; result and explanation are shown.
5. **Settings:** Theme, model accuracy metrics, other preferences.
6. **Data analytics:** Dashboard/screen for high-level stats (e.g. scans, detections).

### 3.4 Security & Privacy

- Emails can be processed on the server for real-time scanning; ML can run on the server (Flask) or be omitted so only heuristics run.
- OAuth tokens stored server-side (encrypted); Gmail access is read-only for scanning.
- Quarantined items are stored for admin review (optional token-protected endpoints).

### 3.5 Tech Stack (Summary)

| Layer        | Technology |
|-------------|------------|
| Mobile/UI   | Flutter (Dart) |
| Backend     | Node.js (Express), sessions, CORS |
| Auth        | Google OAuth 2.0 (Gmail scopes) |
| ML training | Python: scikit-learn, LightGBM, XGBoost, CatBoost, TF-IDF, SVD, SMOTE |
| ML inference| Python Flask (optional), joblib-loaded LightGBM + TF-IDF + SVD |
| Email sending| Resend API |
| Data        | CSV datasets; JSON/config for model and brand DB |

---

This document summarizes the **mathematics** of the AI pipeline (features, TF-IDF, SVD, boosting, metrics), the **dataset** sources and preprocessing, and the **overall app** architecture and flows.
