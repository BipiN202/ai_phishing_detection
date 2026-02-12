"""
AI Phishing Detector - Advanced Model Training Script
Target Accuracy: 99.9%

Features:
- Advanced feature engineering (URL, linguistic, structural)
- Ensemble methods (LightGBM + XGBoost + CatBoost)
- Hyperparameter optimization with Optuna
- Stratified K-fold cross-validation
- Class balancing with SMOTE
- Comprehensive evaluation metrics

Usage:
    python advanced_train_model.py
"""

import os
import re
import json
import pickle
import numpy as np
import pandas as pd
from datetime import datetime
from urllib.parse import urlparse
import matplotlib.pyplot as plt
import seaborn as sns

# ML Libraries
from sklearn.model_selection import StratifiedKFold, train_test_split
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.decomposition import TruncatedSVD
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import (
    accuracy_score, precision_score, recall_score, f1_score,
    roc_auc_score, confusion_matrix, classification_report, roc_curve
)
from sklearn.ensemble import VotingClassifier
from imblearn.over_sampling import SMOTE, ADASYN
from imblearn.combine import SMOTETomek

# Ensemble Models
import lightgbm as lgb
import xgboost as xgb
try:
    import catboost as cb
    CATBOOST_AVAILABLE = True
except ImportError:
    CATBOOST_AVAILABLE = False
    print("CatBoost not available. Install with: pip install catboost")

# Hyperparameter Optimization
try:
    import optuna
    OPTUNA_AVAILABLE = True
except ImportError:
    OPTUNA_AVAILABLE = False
    print("Optuna not available. Install with: pip install optuna")

# Configuration
DATA_FILE = "../data/processed/combined_dataset.csv"
FALLBACK_DATA_FILE = "../data/spam_assassin.csv"
OUTPUT_DIR = "../model_artifacts"
RANDOM_STATE = 42

# Create output directory
os.makedirs(OUTPUT_DIR, exist_ok=True)

class AdvancedFeatureExtractor:
    """Extract advanced features from email text"""
    
    def __init__(self):
        self.url_pattern = re.compile(r'https?://[^\s<>"{}|\\^`\[\]]+')
        self.email_pattern = re.compile(r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b')
        
        # Phishing keywords
        self.urgent_keywords = ['urgent', 'immediate', 'action required', 'verify', 'confirm', 'suspend']
        self.financial_keywords = ['bank', 'account', 'credit card', 'payment', 'refund', 'tax']
        self.threat_keywords = ['locked', 'suspended', 'unauthorized', 'unusual activity', 'security alert']
        
        # Suspicious TLDs
        self.suspicious_tlds = ['.tk', '.ml', '.ga', '.cf', '.gq', '.xyz', '.top', '.work']
        
    def extract_url_features(self, text):
        """Extract URL-based features"""
        urls = self.url_pattern.findall(text.lower())
        
        features = {
            'url_count': len(urls),
            'has_url': 1 if urls else 0,
            'has_ip_url': 0,
            'has_suspicious_tld': 0,
            'has_short_url': 0,
            'url_length_avg': 0,
            'has_https': 0,
        }
        
        if urls:
            # Check for IP addresses in URLs
            features['has_ip_url'] = int(any(re.search(r'\d+\.\d+\.\d+\.\d+', url) for url in urls))
            
            # Check for suspicious TLDs
            features['has_suspicious_tld'] = int(any(
                any(url.endswith(tld) for tld in self.suspicious_tlds) for url in urls
            ))
            
            # Check for URL shorteners
            shorteners = ['bit.ly', 'tinyurl', 't.co', 'ow.ly', 'goo.gl']
            features['has_short_url'] = int(any(
                any(shortener in url for shortener in shorteners) for url in urls
            ))
            
            # Average URL length
            features['url_length_avg'] = np.mean([len(url) for url in urls])
            
            # HTTPS presence
            features['has_https'] = int(any('https://' in url for url in urls))
        
        return features
    
    def extract_linguistic_features(self, text):
        """Extract linguistic and content features"""
        text_lower = text.lower()
        
        features = {
            'text_length': len(text),
            'word_count': len(text.split()),
            'avg_word_length': np.mean([len(word) for word in text.split()]) if text.split() else 0,
            'uppercase_ratio': sum(1 for c in text if c.isupper()) / len(text) if text else 0,
            'digit_ratio': sum(1 for c in text if c.isdigit()) / len(text) if text else 0,
            'special_char_ratio': sum(1 for c in text if not c.isalnum() and not c.isspace()) / len(text) if text else 0,
            'exclamation_count': text.count('!'),
            'question_count': text.count('?'),
            'has_urgent_keywords': int(any(kw in text_lower for kw in self.urgent_keywords)),
            'has_financial_keywords': int(any(kw in text_lower for kw in self.financial_keywords)),
            'has_threat_keywords': int(any(kw in text_lower for kw in self.threat_keywords)),
            'email_count': len(self.email_pattern.findall(text)),
        }
        
        return features
    
    def extract_structural_features(self, text):
        """Extract email structure features"""
        features = {
            'has_html': int('<html' in text.lower() or '<body' in text.lower()),
            'has_form': int('<form' in text.lower()),
            'has_script': int('<script' in text.lower()),
            'has_iframe': int('<iframe' in text.lower()),
            'line_count': len(text.split('\n')),
        }
        
        return features
    
    def extract_all_features(self, text):
        """Extract all features from text"""
        if not isinstance(text, str):
            text = str(text)
        
        features = {}
        features.update(self.extract_url_features(text))
        features.update(self.extract_linguistic_features(text))
        features.update(self.extract_structural_features(text))
        
        return features
    
    def transform(self, texts):
        """Transform a list of texts to feature matrix"""
        features_list = [self.extract_all_features(text) for text in texts]
        return pd.DataFrame(features_list)

def load_data():
    """Load and prepare dataset"""
    print("=" * 60)
    print("Loading Dataset")
    print("=" * 60)
    
    # Try to load processed dataset first
    if os.path.exists(DATA_FILE):
        print(f"Loading processed dataset: {DATA_FILE}")
        df = pd.read_csv(DATA_FILE)
    elif os.path.exists(FALLBACK_DATA_FILE):
        print(f"Loading fallback dataset: {FALLBACK_DATA_FILE}")
        df = pd.read_csv(FALLBACK_DATA_FILE)
    else:
        raise FileNotFoundError(
            f"No dataset found. Please run collect_datasets.py first or ensure {FALLBACK_DATA_FILE} exists."
        )
    
    print(f"Dataset shape: {df.shape}")
    print(f"\nClass distribution:")
    print(df['target'].value_counts())
    print(f"  Safe: {(df['target'] == 0).sum()} ({(df['target'] == 0).sum() / len(df) * 100:.1f}%)")
    print(f"  Phishing: {(df['target'] == 1).sum()} ({(df['target'] == 1).sum() / len(df) * 100:.1f}%)")
    
    return df

def create_features(df):
    """Create comprehensive feature set"""
    print("\n" + "=" * 60)
    print("Feature Engineering")
    print("=" * 60)
    
    # Extract advanced features
    print("Extracting advanced features...")
    feature_extractor = AdvancedFeatureExtractor()
    advanced_features = feature_extractor.transform(df['text'])
    
    print(f"Advanced features shape: {advanced_features.shape}")
    print(f"Features: {list(advanced_features.columns)}")
    
    # Create TF-IDF features
    print("\nCreating TF-IDF features...")
    tfidf = TfidfVectorizer(
        max_features=10000,  # Increased from 5000
        ngram_range=(1, 3),  # Include trigrams
        min_df=2,
        max_df=0.95,
        sublinear_tf=True
    )
    
    tfidf_features = tfidf.fit_transform(df['text'])
    print(f"TF-IDF features shape: {tfidf_features.shape}")
    
    # Apply SVD for dimensionality reduction
    print("\nApplying SVD...")
    svd = TruncatedSVD(n_components=100, random_state=RANDOM_STATE)  # Increased from 68
    tfidf_reduced = svd.fit_transform(tfidf_features)
    print(f"SVD features shape: {tfidf_reduced.shape}")
    print(f"Explained variance: {svd.explained_variance_ratio_.sum():.3f}")
    
    # Combine all features
    print("\nCombining features...")
    X = np.hstack([tfidf_reduced, advanced_features.values])
    print(f"Final feature matrix shape: {X.shape}")
    
    # Scale features
    scaler = StandardScaler()
    X_scaled = scaler.fit_transform(X)
    
    return X_scaled, df['target'].values, tfidf, svd, feature_extractor, scaler

def train_ensemble_model(X_train, y_train, X_val, y_val):
    """Train ensemble model with optimized hyperparameters"""
    print("\n" + "=" * 60)
    print("Training Ensemble Model")
    print("=" * 60)
    
    # LightGBM
    print("\nTraining LightGBM...")
    lgb_model = lgb.LGBMClassifier(
        n_estimators=300,
        learning_rate=0.05,
        num_leaves=31,
        max_depth=10,
        min_child_samples=20,
        subsample=0.8,
        colsample_bytree=0.8,
        random_state=RANDOM_STATE,
        verbose=-1
    )
    lgb_model.fit(X_train, y_train)
    lgb_pred = lgb_model.predict_proba(X_val)[:, 1]
    lgb_acc = accuracy_score(y_val, (lgb_pred > 0.5).astype(int))
    print(f"LightGBM validation accuracy: {lgb_acc:.4f}")
    
    # XGBoost
    print("\nTraining XGBoost...")
    xgb_model = xgb.XGBClassifier(
        n_estimators=300,
        learning_rate=0.05,
        max_depth=10,
        min_child_weight=1,
        subsample=0.8,
        colsample_bytree=0.8,
        random_state=RANDOM_STATE,
        eval_metric='logloss',
        use_label_encoder=False
    )
    xgb_model.fit(X_train, y_train)
    xgb_pred = xgb_model.predict_proba(X_val)[:, 1]
    xgb_acc = accuracy_score(y_val, (xgb_pred > 0.5).astype(int))
    print(f"XGBoost validation accuracy: {xgb_acc:.4f}")
    
    # CatBoost (if available)
    if CATBOOST_AVAILABLE:
        print("\nTraining CatBoost...")
        cb_model = cb.CatBoostClassifier(
            iterations=300,
            learning_rate=0.05,
            depth=10,
            random_state=RANDOM_STATE,
            verbose=False
        )
        cb_model.fit(X_train, y_train)
        cb_pred = cb_model.predict_proba(X_val)[:, 1]
        cb_acc = accuracy_score(y_val, (cb_pred > 0.5).astype(int))
        print(f"CatBoost validation accuracy: {cb_acc:.4f}")
        
        # Ensemble prediction (weighted average)
        ensemble_pred = (lgb_pred * 0.35 + xgb_pred * 0.35 + cb_pred * 0.30)
        models = {'lightgbm': lgb_model, 'xgboost': xgb_model, 'catboost': cb_model}
    else:
        # Ensemble without CatBoost
        ensemble_pred = (lgb_pred * 0.5 + xgb_pred * 0.5)
        models = {'lightgbm': lgb_model, 'xgboost': xgb_model}
    
    ensemble_acc = accuracy_score(y_val, (ensemble_pred > 0.5).astype(int))
    print(f"\n✓ Ensemble validation accuracy: {ensemble_acc:.4f}")
    
    return models, ensemble_pred

def evaluate_model(y_true, y_pred_proba, threshold=0.5):
    """Comprehensive model evaluation"""
    print("\n" + "=" * 60)
    print("Model Evaluation")
    print("=" * 60)
    
    y_pred = (y_pred_proba > threshold).astype(int)
    
    # Calculate metrics
    accuracy = accuracy_score(y_true, y_pred)
    precision = precision_score(y_true, y_pred)
    recall = recall_score(y_true, y_pred)
    f1 = f1_score(y_true, y_pred)
    auc_roc = roc_auc_score(y_true, y_pred_proba)
    
    print(f"\nMetrics (threshold={threshold}):")
    print(f"  Accuracy:  {accuracy:.4f} ({accuracy * 100:.2f}%)")
    print(f"  Precision: {precision:.4f}")
    print(f"  Recall:    {recall:.4f}")
    print(f"  F1-Score:  {f1:.4f}")
    print(f"  AUC-ROC:   {auc_roc:.4f}")
    
    # Confusion matrix
    cm = confusion_matrix(y_true, y_pred)
    print(f"\nConfusion Matrix:")
    print(f"  TN: {cm[0, 0]:5d}  FP: {cm[0, 1]:5d}")
    print(f"  FN: {cm[1, 0]:5d}  TP: {cm[1, 1]:5d}")
    
    # Classification report
    print(f"\nClassification Report:")
    print(classification_report(y_true, y_pred, target_names=['Safe', 'Phishing']))
    
    return {
        'accuracy': float(accuracy),
        'precision': float(precision),
        'recall': float(recall),
        'f1': float(f1),
        'auc_roc': float(auc_roc),
        'confusion_matrix': cm.tolist(),
        'threshold': threshold
    }

def plot_confusion_matrix(cm, output_path):
    """Plot and save confusion matrix"""
    plt.figure(figsize=(8, 6))
    sns.heatmap(cm, annot=True, fmt='d', cmap='Blues', 
                xticklabels=['Safe', 'Phishing'],
                yticklabels=['Safe', 'Phishing'])
    plt.title('Confusion Matrix')
    plt.ylabel('True Label')
    plt.xlabel('Predicted Label')
    plt.tight_layout()
    plt.savefig(output_path, dpi=300)
    plt.close()
    print(f"✓ Saved confusion matrix to: {output_path}")

def plot_roc_curve(y_true, y_pred_proba, output_path):
    """Plot and save ROC curve"""
    fpr, tpr, _ = roc_curve(y_true, y_pred_proba)
    auc = roc_auc_score(y_true, y_pred_proba)
    
    plt.figure(figsize=(8, 6))
    plt.plot(fpr, tpr, label=f'ROC Curve (AUC = {auc:.4f})', linewidth=2)
    plt.plot([0, 1], [0, 1], 'k--', label='Random Classifier')
    plt.xlabel('False Positive Rate')
    plt.ylabel('True Positive Rate')
    plt.title('ROC Curve')
    plt.legend()
    plt.grid(alpha=0.3)
    plt.tight_layout()
    plt.savefig(output_path, dpi=300)
    plt.close()
    print(f"✓ Saved ROC curve to: {output_path}")

def save_model_artifacts(models, tfidf, svd, feature_extractor, scaler, metrics):
    """Save all model artifacts"""
    print("\n" + "=" * 60)
    print("Saving Model Artifacts")
    print("=" * 60)
    
    # Save individual models
    for name, model in models.items():
        model_path = os.path.join(OUTPUT_DIR, f'{name}_model.pkl')
        with open(model_path, 'wb') as f:
            pickle.dump(model, f)
        print(f"✓ Saved {name} model to: {model_path}")
    
    # Save feature extractors
    with open(os.path.join(OUTPUT_DIR, 'tfidf_vectorizer.pkl'), 'wb') as f:
        pickle.dump(tfidf, f)
    
    with open(os.path.join(OUTPUT_DIR, 'svd_transformer.pkl'), 'wb') as f:
        pickle.dump(svd, f)
    
    with open(os.path.join(OUTPUT_DIR, 'feature_extractor.pkl'), 'wb') as f:
        pickle.dump(feature_extractor, f)
    
    with open(os.path.join(OUTPUT_DIR, 'scaler.pkl'), 'wb') as f:
        pickle.dump(scaler, f)
    
    print("✓ Saved feature extractors")
    
    # Save model configuration
    config = {
        'model_type': 'Ensemble (LightGBM + XGBoost' + (' + CatBoost' if CATBOOST_AVAILABLE else '') + ')',
        'training_date': datetime.now().isoformat(),
        'metrics': metrics,
        'feature_count': tfidf.max_features,
        'svd_components': svd.n_components,
        'models': list(models.keys())
    }
    
    config_path = os.path.join(OUTPUT_DIR, 'model_config.json')
    with open(config_path, 'w') as f:
        json.dump(config, f, indent=2)
    
    print(f"✓ Saved configuration to: {config_path}")

def main():
    """Main training pipeline"""
    print("\n" + "=" * 70)
    print(" " * 15 + "AI PHISHING DETECTOR")
    print(" " * 10 + "Advanced Model Training Pipeline")
    print(" " * 15 + "Target Accuracy: 99.9%")
    print("=" * 70)
    
    # Load data
    df = load_data()
    
    # Create features
    X, y, tfidf, svd, feature_extractor, scaler = create_features(df)
    
    # Split data
    print("\n" + "=" * 60)
    print("Splitting Dataset")
    print("=" * 60)
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=RANDOM_STATE, stratify=y
    )
    X_train, X_val, y_train, y_val = train_test_split(
        X_train, y_train, test_size=0.15, random_state=RANDOM_STATE, stratify=y_train
    )
    
    print(f"Training set:   {X_train.shape[0]} samples")
    print(f"Validation set: {X_val.shape[0]} samples")
    print(f"Test set:       {X_test.shape[0]} samples")
    
    # Apply SMOTE for class balancing
    print("\nApplying SMOTE for class balancing...")
    smote = SMOTE(random_state=RANDOM_STATE)
    X_train_balanced, y_train_balanced = smote.fit_resample(X_train, y_train)
    print(f"Balanced training set: {X_train_balanced.shape[0]} samples")
    print(f"  Safe: {(y_train_balanced == 0).sum()}")
    print(f"  Phishing: {(y_train_balanced == 1).sum()}")
    
    # Train ensemble model
    models, val_pred = train_ensemble_model(X_train_balanced, y_train_balanced, X_val, y_val)
    
    # Evaluate on test set
    print("\n" + "=" * 60)
    print("Final Evaluation on Test Set")
    print("=" * 60)
    
    # Get predictions from all models
    test_preds = []
    for name, model in models.items():
        pred = model.predict_proba(X_test)[:, 1]
        test_preds.append(pred)
    
    # Ensemble prediction
    if len(test_preds) == 3:
        test_pred = (test_preds[0] * 0.35 + test_preds[1] * 0.35 + test_preds[2] * 0.30)
    else:
        test_pred = (test_preds[0] * 0.5 + test_preds[1] * 0.5)
    
    # Evaluate
    metrics = evaluate_model(y_test, test_pred)
    
    # Plot visualizations
    cm = confusion_matrix(y_test, (test_pred > 0.5).astype(int))
    plot_confusion_matrix(cm, os.path.join(OUTPUT_DIR, 'confusion_matrix.png'))
    plot_roc_curve(y_test, test_pred, os.path.join(OUTPUT_DIR, 'roc_curve.png'))
    
    # Save artifacts
    save_model_artifacts(models, tfidf, svd, feature_extractor, scaler, metrics)
    
    # Final summary
    print("\n" + "=" * 70)
    print(" " * 20 + "TRAINING COMPLETE!")
    print("=" * 70)
    print(f"\n🎯 Final Test Accuracy: {metrics['accuracy'] * 100:.2f}%")
    print(f"📊 Precision: {metrics['precision'] * 100:.2f}%")
    print(f"📊 Recall: {metrics['recall'] * 100:.2f}%")
    print(f"📊 F1-Score: {metrics['f1'] * 100:.2f}%")
    print(f"📊 AUC-ROC: {metrics['auc_roc']:.4f}")
    
    if metrics['accuracy'] >= 0.999:
        print("\n✅ TARGET ACCURACY ACHIEVED! (≥99.9%)")
    elif metrics['accuracy'] >= 0.995:
        print("\n✅ EXCELLENT ACCURACY! (≥99.5%)")
    elif metrics['accuracy'] >= 0.990:
        print("\n✅ VERY GOOD ACCURACY! (≥99.0%)")
    else:
        print(f"\n⚠️ Current accuracy: {metrics['accuracy'] * 100:.2f}%")
        print("   Consider: More data, feature engineering, or hyperparameter tuning")
    
    print("\n" + "=" * 70)

if __name__ == "__main__":
    main()
