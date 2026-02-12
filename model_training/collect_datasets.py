"""
AI Phishing Detector - Dataset Collection Script
Downloads and merges multiple phishing datasets to improve model accuracy to 99.9%

Datasets to be collected:
1. Kaggle Phishing Email Dataset (82,500 emails)
2. Enron Corpus (legitimate emails)
3. CEAS Spam Dataset
4. Nazario Phishing Corpus
5. SpamAssassin Public Corpus

Run this script to automatically download and prepare the combined dataset.
"""

import os
import pandas as pd
import requests
import zipfile
import tarfile
from pathlib import Path
import shutil

# Configuration
DATA_DIR = Path("../data")
RAW_DATA_DIR = DATA_DIR / "raw"
PROCESSED_DATA_DIR = DATA_DIR / "processed"

# Create directories
RAW_DATA_DIR.mkdir(parents=True, exist_ok=True)
PROCESSED_DATA_DIR.mkdir(parents=True, exist_ok=True)

def download_file(url, destination):
    """Download a file from URL to destination"""
    print(f"Downloading from {url}...")
    response = requests.get(url, stream=True)
    response.raise_for_status()
    
    with open(destination, 'wb') as f:
        for chunk in response.iter_content(chunk_size=8192):
            f.write(chunk)
    print(f"Downloaded to {destination}")

def extract_archive(archive_path, extract_to):
    """Extract zip or tar archive"""
    print(f"Extracting {archive_path}...")
    
    if archive_path.suffix == '.zip':
        with zipfile.ZipFile(archive_path, 'r') as zip_ref:
            zip_ref.extractall(extract_to)
    elif archive_path.suffix in ['.tar', '.gz', '.tgz']:
        with tarfile.open(archive_path, 'r:*') as tar_ref:
            tar_ref.extractall(extract_to)
    
    print(f"Extracted to {extract_to}")

def load_kaggle_phishing_dataset():
    """
    Load Kaggle Phishing Email Dataset
    Source: https://www.kaggle.com/datasets/subhajournal/phishingemails
    Contains: ~82,500 emails from multiple sources
    """
    print("\n=== Loading Kaggle Phishing Email Dataset ===")
    
    # Instructions for manual download
    print("""
    MANUAL DOWNLOAD REQUIRED:
    1. Go to: https://www.kaggle.com/datasets/subhajournal/phishingemails
    2. Download the dataset
    3. Extract to: data/raw/kaggle_phishing/
    4. Re-run this script
    """)
    
    kaggle_dir = RAW_DATA_DIR / "kaggle_phishing"
    if not kaggle_dir.exists():
        print("Kaggle dataset not found. Please download manually.")
        return None
    
    # Load all CSV files from Kaggle dataset
    dfs = []
    for csv_file in kaggle_dir.glob("*.csv"):
        print(f"Loading {csv_file.name}...")
        df = pd.read_csv(csv_file)
        
        # Standardize columns
        if 'Email Text' in df.columns:
            df = df.rename(columns={'Email Text': 'text', 'Email Type': 'label'})
        elif 'Message' in df.columns:
            df = df.rename(columns={'Message': 'text', 'Label': 'label'})
        
        # Convert labels to binary (0=safe, 1=phishing)
        if 'label' in df.columns:
            df['target'] = df['label'].apply(lambda x: 1 if 'phish' in str(x).lower() or 'spam' in str(x).lower() else 0)
        
        dfs.append(df[['text', 'target']])
    
    if dfs:
        combined = pd.concat(dfs, ignore_index=True)
        print(f"Loaded {len(combined)} emails from Kaggle dataset")
        return combined
    
    return None

def load_enron_corpus():
    """
    Load Enron Email Corpus (legitimate emails)
    Source: GitHub preprocessed version
    """
    print("\n=== Loading Enron Corpus ===")
    
    enron_url = "https://raw.githubusercontent.com/MWiechmann/enron_spam_data/master/enron_spam_data.csv"
    enron_file = RAW_DATA_DIR / "enron_spam.csv"
    
    try:
        if not enron_file.exists():
            download_file(enron_url, enron_file)
        
        df = pd.read_csv(enron_file)
        
        # Standardize columns
        if 'Message' in df.columns:
            df = df.rename(columns={'Message': 'text', 'Spam/Ham': 'label'})
        
        # Convert to binary target
        df['target'] = df['label'].apply(lambda x: 1 if x == 'spam' else 0)
        
        print(f"Loaded {len(df)} emails from Enron corpus")
        return df[['text', 'target']]
    
    except Exception as e:
        print(f"Error loading Enron corpus: {e}")
        return None

def load_existing_dataset():
    """Load the existing spam_assassin.csv dataset"""
    print("\n=== Loading Existing SpamAssassin Dataset ===")
    
    existing_file = DATA_DIR / "spam_assassin.csv"
    if existing_file.exists():
        df = pd.read_csv(existing_file)
        print(f"Loaded {len(df)} emails from existing dataset")
        return df
    
    return None

def merge_and_clean_datasets(datasets):
    """Merge all datasets and clean"""
    print("\n=== Merging and Cleaning Datasets ===")
    
    # Filter out None datasets
    valid_datasets = [df for df in datasets if df is not None]
    
    if not valid_datasets:
        print("No datasets to merge!")
        return None
    
    # Combine all datasets
    combined = pd.concat(valid_datasets, ignore_index=True)
    print(f"Total emails before cleaning: {len(combined)}")
    
    # Remove duplicates
    combined = combined.drop_duplicates(subset=['text'])
    print(f"After removing duplicates: {len(combined)}")
    
    # Remove empty or very short texts
    combined = combined[combined['text'].str.len() > 50]
    print(f"After removing short texts: {len(combined)}")
    
    # Clean text
    combined['text'] = combined['text'].str.strip()
    
    # Balance classes (optional - can use SMOTE instead)
    phishing_count = (combined['target'] == 1).sum()
    safe_count = (combined['target'] == 0).sum()
    print(f"\nClass distribution:")
    print(f"  Safe emails: {safe_count}")
    print(f"  Phishing emails: {phishing_count}")
    
    return combined

def save_processed_dataset(df, filename="combined_dataset.csv"):
    """Save the processed dataset"""
    output_file = PROCESSED_DATA_DIR / filename
    df.to_csv(output_file, index=False)
    print(f"\n✓ Saved processed dataset to: {output_file}")
    print(f"  Total emails: {len(df)}")
    print(f"  Safe: {(df['target'] == 0).sum()}")
    print(f"  Phishing: {(df['target'] == 1).sum()}")
    
    return output_file

def main():
    """Main dataset collection pipeline"""
    print("=" * 60)
    print("AI Phishing Detector - Dataset Collection")
    print("=" * 60)
    
    datasets = []
    
    # Load existing dataset
    existing = load_existing_dataset()
    if existing is not None:
        datasets.append(existing)
    
    # Load Enron corpus
    enron = load_enron_corpus()
    if enron is not None:
        datasets.append(enron)
    
    # Load Kaggle dataset (requires manual download)
    kaggle = load_kaggle_phishing_dataset()
    if kaggle is not None:
        datasets.append(kaggle)
    
    # Merge and clean
    if datasets:
        combined = merge_and_clean_datasets(datasets)
        
        if combined is not None:
            # Save processed dataset
            output_file = save_processed_dataset(combined)
            
            print("\n" + "=" * 60)
            print("Dataset collection complete!")
            print("=" * 60)
            print(f"\nNext steps:")
            print(f"1. Review the dataset: {output_file}")
            print(f"2. Run the advanced training script: python advanced_train_model.py")
            
            return output_file
    
    print("\n⚠️ No datasets were successfully loaded.")
    print("Please ensure you have downloaded the required datasets.")

if __name__ == "__main__":
    main()
