"""
ML Inference Service for AI Phishing Detector
Loads trained LightGBM model and provides prediction endpoint
"""
import os
import sys
import joblib
import numpy as np
from flask import Flask, request, jsonify
from flask_cors import CORS

app = Flask(__name__)
CORS(app)

# Load model artifacts
MODEL_DIR = os.path.join(os.path.dirname(__file__), '..', 'model_artifacts')
model = None
tfidf_vectorizer = None
svd_transformer = None

def load_models():
    """Load trained model and transformers"""
    global model, tfidf_vectorizer, svd_transformer
    
    try:
        model_path = os.path.join(MODEL_DIR, 'best_lgb_model.pkl')
        tfidf_path = os.path.join(MODEL_DIR, 'tfidf_vectorizer.pkl')
        svd_path = os.path.join(MODEL_DIR, 'svd_transformer.pkl')
        
        print(f"Loading model from {model_path}")
        model = joblib.load(model_path)
        
        print(f"Loading TF-IDF vectorizer from {tfidf_path}")
        tfidf_vectorizer = joblib.load(tfidf_path)
        
        print(f"Loading SVD transformer from {svd_path}")
        svd_transformer = joblib.load(svd_path)
        
        print("✓ All models loaded successfully")
        return True
    except Exception as e:
        print(f"Error loading models: {e}")
        return False

@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'model_loaded': model is not None,
        'service': 'ml-inference'
    })

@app.route('/predict', methods=['POST'])
def predict():
    """
    Predict phishing probability for email text
    
    Request body:
    {
        "text": "combined subject and body text"
    }
    
    Response:
    {
        "risk_score": 0-100,
        "classification": "SAFE" | "PHISHING",
        "probability": 0.0-1.0,
        "confidence": 0.0-1.0
    }
    """
    try:
        if not model or not tfidf_vectorizer or not svd_transformer:
            return jsonify({
                'error': 'Model not loaded',
                'risk_score': 50,
                'classification': 'UNKNOWN'
            }), 500
        
        data = request.get_json()
        if not data or 'text' not in data:
            return jsonify({'error': 'Missing text field'}), 400
        
        text = data['text']
        if not text or not isinstance(text, str):
            return jsonify({'error': 'Invalid text field'}), 400
        
        # Preprocess text (same as training)
        text = text.strip()[:20000]  # Limit length
        
        # Transform text using TF-IDF
        tfidf_features = tfidf_vectorizer.transform([text])
        
        # Apply SVD dimensionality reduction
        svd_features = svd_transformer.transform(tfidf_features)
        
        # Predict probability
        probability = model.predict_proba(svd_features)[0][1]  # Probability of phishing class
        
        # Calculate risk score (0-100)
        risk_score = int(probability * 100)
        
        # Classification based on threshold from model_config.json (0.004917...)
        # Since threshold is very low, almost anything > 0.5% is phishing
        # For practical use, we'll use a higher threshold of 40%
        classification = 'PHISHING' if probability >= 0.40 else 'SAFE'
        
        # Confidence is how far from decision boundary (0.4)
        confidence = abs(probability - 0.4) / 0.6  # Normalized to 0-1
        
        return jsonify({
            'risk_score': risk_score,
            'classification': classification,
            'probability': float(probability),
            'confidence': float(confidence)
        })
        
    except Exception as e:
        print(f"Prediction error: {e}")
        return jsonify({
            'error': str(e),
            'risk_score': 50,
            'classification': 'UNKNOWN'
        }), 500

if __name__ == '__main__':
    print("Starting ML Inference Service...")
    
    if load_models():
        port = int(os.environ.get('ML_SERVICE_PORT', 5000))
        print(f"✓ ML service starting on port {port}")
        app.run(host='0.0.0.0', port=port, debug=False)
    else:
        print("✗ Failed to load models. Exiting.")
        sys.exit(1)
