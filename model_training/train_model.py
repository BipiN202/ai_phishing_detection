# AI Phishing Detector - Model Training Script
# 
# This script is designed to run in Google Colab.
# It uses TensorFlow Lite Model Maker to train a lightweight text classification model
# optimized for mobile devices.

import os

# 1. Install necessary packages
print("Installing dependencies...")
os.system('pip install -q tflite-model-maker')

# 2. Import Libraries
import numpy as np
import pandas as pd
import tensorflow as tf
from tflite_model_maker import model_spec
from tflite_model_maker import text_classifier
from tflite_model_maker.config import ExportFormat
from tflite_model_maker.text_classifier import AverageWordVecSpec
from tflite_model_maker.text_classifier import DataLoader

# 3. Load Dataset
print("\nLoading dataset...")
# If running in Colab, you will upload the csv manually or mount drive
# For this script we assume 'spam_assassin.csv' is in the current directory
data_file = 'spam_assassin.csv'

if not os.path.exists(data_file):
    print(f"ERROR: {data_file} not found. Please upload it to the Colab files section.")
else:
    # Read CSV
    df = pd.read_csv(data_file)
    print(f"Dataset loaded. Total rows: {len(df)}")
    
    # 4. Prepare Data
    # Convert 'target' to label format if needed, but Model Maker handles integers fine
    # Split data
    train_data = DataLoader.from_csv(
        filename=data_file,
        text_column='text',
        label_column='target',
        model_spec=model_spec.get('average_word_vec'),
        is_training=True,
        shuffle=True
    )
    test_data = DataLoader.from_csv(
        filename=data_file,
        text_column='text',
        label_column='target',
        model_spec=model_spec.get('average_word_vec'),
        is_training=False
    )

    # 5. Customize Model Architecture
    # We use Average Word Vector for extreme speed and small size (perfect for mobile)
    spec = AverageWordVecSpec(
        wordvec_dim=16,
        seq_len=256,
        dropout_rate=0.2,
    )

    # 6. Train the Model
    print("\nTraining model...")
    model = text_classifier.create(
        train_data, 
        model_spec=spec, 
        epochs=10, 
        batch_size=32,
        validation_data=test_data
    )

    # 7. Evaluate
    print("\nEvaluating model...")
    loss, acc = model.evaluate(test_data)
    print(f"Test Accuracy: {acc:.4f}")

    # 8. Export to TFLite
    print("\nExporting to TFLite and Vocabulary...")
    model.export(export_dir='.', export_format=[ExportFormat.TFLITE, ExportFormat.VOCAB])
    
    # Rename for clarity
    if os.path.exists('model.tflite'):
        os.rename('model.tflite', 'phishing_model.tflite')
        print("SUCCESS: Model saved as 'phishing_model.tflite'")
        print("Please download this file and place it in your Flutter app's 'assets/' folder.")
    else:
        print("Error: Model export failed.")
