import 'dart:io';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../../models/email_message.dart';
import '../../models/inference_result.dart';

/// TFLiteInferenceService (Native Implementation)
/// - Loads a TFLite model via tflite_flutter
/// - Loads a vocabulary file for text tokenization
/// - Runs inference to detect phishing probabilities
class TFLiteInferenceService {
  TFLiteInferenceService._privateConstructor();
  static final TFLiteInferenceService instance = TFLiteInferenceService._privateConstructor();

  Interpreter? _interpreter;
  Map<String, int>? _vocab;
  final int _seqLen = 256;
  bool _isReady = false;

  /// Load model and vocabulary from assets
  Future<void> loadModel(String modelPath, String vocabPath) async {
    try {
      // Load Interpreter
      _interpreter = await Interpreter.fromAsset(modelPath);
      
      // Load Vocabulary
      final vocabString = await rootBundle.loadString(vocabPath);
      final lines = vocabString.split('\n');
      _vocab = {};
      for (var i = 0; i < lines.length; i++) {
        final word = lines[i].trim();
        if (word.isNotEmpty) {
          _vocab![word] = i; 
        }
      }
      
      _isReady = true;
      print('Model loaded: $modelPath with ${_vocab!.length} words');
    } catch (e) {
      print('Failed to load model/vocab: $e');
      _isReady = false;
    }
  }

  bool get isReady => _isReady;

  /// Tokenize text using loaded vocabulary
  List<int> tokenize(String text) {
    if (_vocab == null) return [];

    final tokens = text
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9\s]"), ' ') // remove special chars
        .split(RegExp(r"\s+"))
        .where((t) => t.isNotEmpty);

    final ids = <int>[];
    for (final token in tokens) {
      if (_vocab!.containsKey(token)) {
        ids.add(_vocab![token]!);
      } else {
        // Handle unknown words if vocab has <UNK>, otherwise skip or use 1
        if (_vocab!.containsKey('<UNK>')) {
           ids.add(_vocab!['<UNK>']!);
        }
      }
    }
    return ids;
  }

  /// Run inference
  Future<InferenceResult> runInference(EmailMessage msg) async {
    if (!_isReady || _interpreter == null) {
      // Fail safely if model not loaded
      return InferenceResult(
        message: msg, 
        phishingProbability: 0.0, 
        isPhishing: false,
        explanation: {'error': 'Model not loaded'}
      );
    }

    // 1. Tokenize
    final tokens = tokenize(msg.bodyPlain);

    // 2. Pad / Truncate to _seqLen (256)
    final inputIds = List<int>.filled(_seqLen, 0); // 0 is usually PAD
    for (var i = 0; i < tokens.length && i < _seqLen; i++) {
      inputIds[i] = tokens[i];
    }

    // 3. Prepare dimensions: [1, 256]
    var input = [inputIds]; 
    
    // 4. Output buffer: [1, 2]
    var output = List.filled(1 * 2, 0.0).reshape([1, 2]); 
    
    try {
      _interpreter!.run(input, output);
    } catch (e) {
      return InferenceResult(
        message: msg,
        phishingProbability: 0.0,
        isPhishing: false,
        explanation: {'error': 'Inference failed: $e'}
      );
    }

    // 5. Interpret result
    final probSpam = output[0][1]; 

    return InferenceResult(
      message: msg,
      phishingProbability: probSpam,
      isPhishing: probSpam > 0.5,
      explanation: {
        'confidence': probSpam,
        'tokens_found': tokens.length,
        'engine': 'TFLite Native'
      },
    );
  }
}
