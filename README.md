# AI Phishing Detector

**A privacy-focused, AI-powered mobile application for real-time phishing detection.**

## 🛡️ Project Overview

I am developing an AI-powered phishing detection mobile application that automatically scans and flags emails before the user is allowed to access them, to ensure maximum safety.

In this system, every incoming email is pre-processed and analyzed in the background using a machine learning model. The app examines key features such as:
- Suspicious keywords and urgent language
- Sender identity mismatches
- Malicious URLs
- Email structure and tone
- Presence of social engineering patterns

## 🤖 AI Engine

A **Lightweight ML model (LightGBM via AutoGluon)** is used for classification because it provides high accuracy, fast execution, and low resource consumption, making it suitable for mobile devices.

## 🎯 Key Goals

- **Real-time detection**: Immediate analysis of incoming emails.
- **On-device processing**: Privacy-focused architecture; no email data leaves the device.
- **High accuracy**: robust classification using LightGBM.
- **Explainable AI**: The system explains *why* an email was flagged.
- **Automatic protection**: Emails are flagged before the user opens them.

## 🔒 Security Workflow

1. **Pre-access Scan**: This app checks and flags emails before user access.
2. **Flagging**: If detected as phishing:
   - It is flagged before opening.
   - A warning label is displayed.
   - The email is moved to a danger section.
   - An explanation is generated.
3. **Safe Access**: If safe, the user is allowed to open it normally.

## 🚀 Getting Started

This project is a Flutter application.

### Prerequisites
- Flutter SDK
- Android/iOS Emulator or Device

### Installation
1. Clone the repository
2. Run `flutter pub get`
3. Run `flutter run`

## 📚 Documentation
For more detailed information, see:
- [Session Completion Summary](SESSION_COMPLETION_SUMMARY.md)
- [Implementation Guide](IMPLEMENTATION_GUIDE.md)
