import '../../models/email_message.dart';
import '../../models/inference_result.dart';

/// TFLiteInferenceService (Web/Stub Implementation)
/// - Mocks TFLite behavior for Web support
/// - Uses simple keyword heuristics since TFLite FFI is not supported on Web
class TFLiteInferenceService {
  TFLiteInferenceService._privateConstructor();
  static final TFLiteInferenceService instance = TFLiteInferenceService._privateConstructor();

  bool _isReady = false;

  Future<void> loadModel(String modelPath, String vocabPath) async {
    print('WEB MODE: Skipping TFLite load. Using mock inference.');
    _isReady = true;
  }

  bool get isReady => _isReady;

  List<int> tokenize(String text) {
    return []; // No tokenization on web
  }

  Future<InferenceResult> runInference(EmailMessage msg) async {
    // Simple Mock Logic for Demo
    final text = msg.bodyPlain.toLowerCase();
    
    double score = 0.1;
    final keywords = ['urgent', 'verify', 'account', 'password', 'bank', 'login'];
    int matches = 0;
    
    for (var k in keywords) {
      if (text.contains(k)) {
        score += 0.15;
        matches++;
      }
    }
    
    if (score > 0.99) score = 0.99;

    return InferenceResult(
      message: msg,
      phishingProbability: score,
      isPhishing: score > 0.5,
      explanation: {
        'note': 'Running in WEB/Validation Mode (Mock AI)',
        'keyword_matches': matches,
        'engine': 'Web Mock'
      },
    );
  }
}
