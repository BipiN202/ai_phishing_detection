import 'email_message.dart';

class InferenceResult {
  final EmailMessage message;
  final double phishingProbability;
  final bool isPhishing;
  final Map<String, dynamic> explanation;

  InferenceResult({
    required this.message,
    required this.phishingProbability,
    required this.isPhishing,
    required this.explanation,
  });

  Map<String, dynamic> toJson() => {
        'message': message.toJson(),
        'phishingProbability': phishingProbability,
        'isPhishing': isPhishing,
        'explanation': explanation,
      };
}
