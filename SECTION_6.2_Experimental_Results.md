# 6.2 Experimental Results

After training the machine learning model, the system was evaluated on a held-out **testing dataset** using stratified sampling to preserve the class distribution. The results demonstrate that the model can effectively distinguish between phishing and legitimate emails based on textual patterns (TF-IDF, SVD-reduced features, and hand-crafted URL, linguistic, and structural features).

## Quantitative results

The following performance metrics were obtained on the test set:

| Metric    | Value   | Interpretation |
|----------|---------|-----------------|
| **Accuracy**  | **98.45%** | Proportion of emails correctly classified as phishing or safe. |
| **Precision**| **97.13%** | Of all emails predicted as phishing, 97.13% were truly malicious. |
| **Recall**   | **98.15%** | The system identified 98.15% of all actual phishing emails in the dataset. |
| **F1-score** | **97.64%** | Harmonic mean of precision and recall; balanced measure of detection performance. |
| **AUC-ROC**  | **0.999**  | Excellent discriminative ability across all classification thresholds. |

These values indicate that the combination of machine learning (LightGBM gradient boosting) with NLP-based feature extraction achieves high detection accuracy while keeping false positives and false negatives low.

## Confusion matrix

A **confusion matrix** was generated to analyze classification performance in terms of:

- **True Positives (TP):** Phishing emails correctly identified as phishing.
- **True Negatives (TN):** Safe emails correctly identified as safe.
- **False Positives (FP):** Safe emails incorrectly flagged as phishing.
- **False Negatives (FN):** Phishing emails incorrectly classified as safe.

The matrix is saved as `confusion_matrix.png` in the `model_artifacts` folder after training. Rows represent the true label (Safe / Phishing) and columns represent the predicted label. The high recall (98.15%) indicates a low number of false negatives, and the high precision (97.13%) indicates a relatively low number of false positives, consistent with the model’s strong overall performance.

## Conclusion

The evaluation results indicate that machine learning techniques combined with NLP feature extraction can significantly improve phishing detection accuracy. The model achieves approximately **98.45% accuracy**, **97.13% precision**, **98.15% recall**, and **97.64% F1-score** on the test set, with an **AUC-ROC of 0.999**, demonstrating that the approach is effective for distinguishing phishing from legitimate emails in practice.
