import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../models/scan_result.dart'; // Import RiskLevel

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppConstants.paddingMedium,
        vertical: AppConstants.paddingSmall,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppConstants.borderRadiusLarge),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(AppConstants.paddingLarge),
          child: child,
        ),
      ),
    );
  }
}

class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final bool isLoading;
  final bool isPrimary;

  const AppButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.isPrimary = true,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: isPrimary
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        foregroundColor: isPrimary
            ? Theme.of(context).colorScheme.onPrimary
            : Theme.of(context).colorScheme.onSurfaceVariant,
        minimumSize: const Size(double.infinity, 48),
      ),
      child: isLoading
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(text, style: const TextStyle(fontSize: 16)),
    );
  }
}

class RiskIndicator extends StatelessWidget {
  final RiskLevel riskLevel; // Helper Enum
  final double confidence;
  final double? size;

  const RiskIndicator({
    super.key,
    required this.riskLevel,
    required this.confidence,
    this.size,
  });

  @override
  Widget build(BuildContext context) {
    final isSafe = riskLevel == RiskLevel.safe;
    final color = isSafe ? AppConstants.colorSafe : AppConstants.colorPhishing;
    final icon = isSafe ? AppConstants.iconSafe : AppConstants.iconPhishing;
    final containerSize = size ?? 120;
    final isSmall = containerSize < 80;
    
    // Display text
    final riskText = isSafe ? 'Safe' : (riskLevel == RiskLevel.suspicious ? 'Suspicious' : 'Phishing');

    return Container(
      width: containerSize,
      height: containerSize,
      padding: const EdgeInsets.all(AppConstants.paddingMedium),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppConstants.borderRadiusLarge),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: isSmall ? 24 : 48,
            color: color,
          ),
          if (!isSmall) ...[
            const SizedBox(height: AppConstants.paddingMedium),
            Text(
              riskText,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: AppConstants.paddingSmall),
            Text(
              '${(confidence * 100).toStringAsFixed(1)}% Confidence',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: color,
                  ),
              textAlign: TextAlign.center,
            ),
          ] else ...[
            const SizedBox(height: AppConstants.paddingSmall),
            Text(
              riskText,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}