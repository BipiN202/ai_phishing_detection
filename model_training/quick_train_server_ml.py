"""
Train TF-IDF + SVD + LightGBM artifacts for server/ml_service.py.

Uses data/spam_assassin.csv (text, target). Run once from repo root:
  python model_training/quick_train_server_ml.py

Outputs to model_artifacts/: best_lgb_model.pkl, tfidf_vectorizer.pkl, svd_transformer.pkl
"""
from __future__ import annotations

import os
import sys

import joblib
import numpy as np
import pandas as pd
from sklearn.decomposition import TruncatedSVD
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.model_selection import train_test_split
from lightgbm import LGBMClassifier

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DATA_FILE = os.path.join(ROOT, "data", "spam_assassin.csv")
OUT_DIR = os.path.join(ROOT, "model_artifacts")

TFIDF_MAX_FEATURES = 5000
SVD_COMPONENTS = 68
RANDOM_STATE = 42


def main() -> int:
    if not os.path.isfile(DATA_FILE):
        print(f"Missing dataset: {DATA_FILE}")
        return 1

    os.makedirs(OUT_DIR, exist_ok=True)

    df = pd.read_csv(DATA_FILE)
    if "text" not in df.columns or "target" not in df.columns:
        print("CSV must have columns: text, target")
        return 1

    texts = df["text"].astype(str).fillna("")
    y = df["target"].astype(int).values

    X_train, X_test, y_train, y_test = train_test_split(
        texts, y, test_size=0.2, random_state=RANDOM_STATE, stratify=y
    )

    print("Fitting TF-IDF...")
    tfidf = TfidfVectorizer(max_features=TFIDF_MAX_FEATURES, ngram_range=(1, 2), min_df=2)
    X_train_tfidf = tfidf.fit_transform(X_train)
    X_test_tfidf = tfidf.transform(X_test)

    print(f"Fitting TruncatedSVD (n_components={SVD_COMPONENTS})...")
    n_comp = min(SVD_COMPONENTS, X_train_tfidf.shape[1] - 1, X_train_tfidf.shape[0] - 1)
    if n_comp < 2:
        n_comp = min(10, X_train_tfidf.shape[1])
    svd = TruncatedSVD(n_components=n_comp, random_state=RANDOM_STATE)
    X_train_svd = svd.fit_transform(X_train_tfidf)
    X_test_svd = svd.transform(X_test_tfidf)

    print("Training LightGBM...")
    clf = LGBMClassifier(
        n_estimators=200,
        learning_rate=0.1,
        num_leaves=31,
        random_state=RANDOM_STATE,
        verbose=-1,
    )
    clf.fit(X_train_svd, y_train)
    acc = float((clf.predict(X_test_svd) == y_test).mean())
    print(f"Holdout accuracy: {acc:.4f}")

    model_path = os.path.join(OUT_DIR, "best_lgb_model.pkl")
    tfidf_path = os.path.join(OUT_DIR, "tfidf_vectorizer.pkl")
    svd_path = os.path.join(OUT_DIR, "svd_transformer.pkl")

    joblib.dump(clf, model_path)
    joblib.dump(tfidf, tfidf_path)
    joblib.dump(svd, svd_path)

    print(f"Wrote:\n  {model_path}\n  {tfidf_path}\n  {svd_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
