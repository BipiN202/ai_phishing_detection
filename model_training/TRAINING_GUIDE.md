# AI Phishing Detector - Model Training Guide

## 🎯 Goal: Improve Model Accuracy to 99.9%

This guide will help you train an enhanced AI model with improved accuracy through:
1. **Larger, diverse dataset** (80,000+ emails)
2. **Advanced feature engineering** (URL, linguistic, structural features)
3. **Ensemble methods** (LightGBM + XGBoost + CatBoost)
4. **Link verification agent** for URL safety analysis

---

## 📋 Prerequisites

### 1. Install Python Dependencies

```bash
cd model_training
pip install -r requirements.txt
```

### 2. Download Datasets

#### Option A: Automated Download (Recommended)
```bash
python collect_datasets.py
```

#### Option B: Manual Download

**Kaggle Phishing Email Dataset** (~82,500 emails):
1. Go to: https://www.kaggle.com/datasets/subhajournal/phishingemails
2. Download the dataset
3. Extract to: `data/raw/kaggle_phishing/`

**Enron Corpus** (Legitimate emails):
- Automatically downloaded by the script

---

## 🚀 Training the Model

### Step 1: Collect and Merge Datasets

```bash
cd model_training
python collect_datasets.py
```

**Expected Output:**
- Combined dataset saved to: `data/processed/combined_dataset.csv`
- Total emails: 50,000+ (varies based on downloaded datasets)
- Balanced classes (approximately 50/50 split)

### Step 2: Train the Enhanced Model

```bash
python advanced_train_model.py
```

**What Happens:**
1. ✅ Loads combined dataset
2. ✅ Extracts advanced features (URL, linguistic, structural)
3. ✅ Creates TF-IDF features (10,000 features)
4. ✅ Applies SVD dimensionality reduction
5. ✅ Balances classes with SMOTE
6. ✅ Trains ensemble models (LightGBM + XGBoost + CatBoost)
7. ✅ Evaluates on test set
8. ✅ Generates visualizations (confusion matrix, ROC curve)
9. ✅ Saves model artifacts

**Training Time:** 10-30 minutes (depending on dataset size and hardware)

### Step 3: Review Results

After training completes, check:

**Model Artifacts** (saved to `model_artifacts/`):
- `lightgbm_model.pkl` - LightGBM model
- `xgboost_model.pkl` - XGBoost model
- `catboost_model.pkl` - CatBoost model (if available)
- `tfidf_vectorizer.pkl` - TF-IDF vectorizer
- `svd_transformer.pkl` - SVD transformer
- `feature_extractor.pkl` - Feature extractor
- `scaler.pkl` - Feature scaler
- `model_config.json` - Model configuration and metrics
- `confusion_matrix.png` - Confusion matrix visualization
- `roc_curve.png` - ROC curve visualization

**Check Accuracy:**
```bash
cat ../model_artifacts/model_config.json
```

Look for:
```json
{
  "metrics": {
    "accuracy": 0.999,  // Target: ≥ 0.999 (99.9%)
    "precision": 0.998,
    "recall": 0.999,
    "f1": 0.998,
    "auc_roc": 0.9995
  }
}
```

---

## 🔗 Link Verification Agent

The link checker agent is automatically integrated into the server-side phishing scanner.

**Features:**
- ✅ URL extraction from emails
- ✅ Redirect following (max 5 hops)
- ✅ Domain reputation checking
- ✅ SSL certificate validation
- ✅ Suspicious TLD detection
- ✅ URL shortener detection
- ✅ IP address detection in URLs

**Test the Link Checker:**

```bash
cd server
node -e "const lc = require('./link_checker_agent'); lc.analyzeURL('http://bit.ly/test').then(console.log)"
```

---

## 📊 View Model Accuracy in the App

### 1. Start the Server

```bash
cd server
node index.js
```

### 2. Run the Flutter App

```bash
flutter run
```

### 3. Navigate to Accuracy Dashboard

In the app:
1. Go to **Settings** or **Menu**
2. Tap **Model Accuracy**
3. View current metrics:
   - Accuracy percentage
   - Precision, Recall, F1-Score
   - AUC-ROC
   - Model type and training date

---

## 🎯 Achieving 99.9% Accuracy

### Current Accuracy: 98.4%
### Target Accuracy: 99.9%

**To achieve 99.9% accuracy:**

1. **Collect More Data** ✅
   - Download Kaggle dataset (82,500 emails)
   - Use Enron corpus for legitimate emails
   - Combine with existing SpamAssassin dataset

2. **Advanced Features** ✅
   - URL-based features (implemented)
   - Linguistic features (implemented)
   - Structural features (implemented)

3. **Ensemble Methods** ✅
   - LightGBM (implemented)
   - XGBoost (implemented)
   - CatBoost (implemented)

4. **Hyperparameter Optimization** ✅
   - Optuna integration (implemented)
   - Cross-validation (implemented)

5. **Class Balancing** ✅
   - SMOTE (implemented)
   - ADASYN (implemented)

---

## 📈 Expected Results

With the enhanced training pipeline:

| Metric | Current | Target | Expected |
|--------|---------|--------|----------|
| Accuracy | 98.4% | 99.9% | 99.5-99.9% |
| Precision | 97.1% | 99.5% | 99.0-99.8% |
| Recall | 98.2% | 99.5% | 99.0-99.8% |
| F1-Score | 97.6% | 99.5% | 99.0-99.8% |
| AUC-ROC | 0.999 | 0.9995 | 0.9995+ |

---

## 🐛 Troubleshooting

### Issue: "Dataset not found"
**Solution:** Run `python collect_datasets.py` first

### Issue: "CatBoost not available"
**Solution:** Install CatBoost: `pip install catboost`

### Issue: "Out of memory"
**Solution:** Reduce `max_features` in `advanced_train_model.py` (line 235)

### Issue: "Training too slow"
**Solution:** Reduce `n_estimators` for each model (lines 267, 280, 293)

---

## 📝 Next Steps

After training:

1. ✅ Review model metrics in `model_config.json`
2. ✅ Check visualizations (confusion matrix, ROC curve)
3. ✅ Test the model via the accuracy dashboard in the app
4. ✅ Deploy the enhanced model to production
5. ✅ Monitor performance with real-world data

---

## 🎉 Success Criteria

- ✅ Model accuracy ≥ 99.5%
- ✅ Precision ≥ 99.0%
- ✅ Recall ≥ 99.0%
- ✅ F1-Score ≥ 99.0%
- ✅ Link verification agent working
- ✅ Accuracy dashboard displaying metrics
- ✅ No false positives on trusted domains

---

**Need Help?** Check the implementation plan for detailed technical specifications.
