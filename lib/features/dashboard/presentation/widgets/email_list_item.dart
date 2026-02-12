import 'package:flutter/material.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/models/scan_result.dart';

class EmailListItem extends StatelessWidget {
  final ScanResult scan;
  final VoidCallback onTap;

  const EmailListItem({
    super.key,
    required this.scan,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPhishing = scan.isPhishing;
    final riskColor = isPhishing ? AppConstants.colorPhishing : AppConstants.colorSafe;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 12.0, 
          horizontal: AppConstants.paddingMedium
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar / Risk Indicator
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: riskColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isPhishing ? Icons.warning_amber_rounded : Icons.shield_outlined,
                color: riskColor,
                size: 24,
              ),
            ),
            const SizedBox(width: AppConstants.paddingMedium),
            
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header: Sender + Time
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          scan.sender.isEmpty ? 'Unknown Sender' : scan.sender,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        _formatDate(scan.timestamp),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  
                  // Subject
                  Text(
                    scan.subject.isEmpty ? '(No Subject)' : scan.subject,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),

                  // Snippet
                  Text(
                    scan.snippet,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    
    if (diff.inDays == 0) {
      return "${date.hour}:${date.minute.toString().padLeft(2, '0')}";
    } else if (diff.inDays < 7) {
      const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return weekdays[date.weekday - 1];
    } else {
      return "${date.day}/${date.month}";
    }
  }
}
