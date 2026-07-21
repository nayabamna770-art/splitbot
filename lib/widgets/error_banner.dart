import 'package:flutter/cupertino.dart';

import '../core/theme.dart';

/// Cupertino-style inline error banner shown above forms (auth screens etc.).
///
/// Renders nothing when [message] is null, so it can stay in the tree and
/// animate in when an error arrives. Optionally dismissible via [onDismiss].
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onDismiss});

  final String? message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final danger = AppTheme.danger.resolveFrom(context);

    return AnimatedSize(
      duration: AppTheme.durationMedium,
      curve: AppTheme.curveStandard,
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: AppTheme.space16),
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.space12,
                vertical: AppTheme.space12,
              ),
              decoration: BoxDecoration(
                color: danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                border: Border.all(
                  color: danger.withValues(alpha: 0.28),
                  width: 0.75,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    CupertinoIcons.exclamationmark_circle_fill,
                    size: 20,
                    color: danger,
                  ),
                  const SizedBox(width: AppTheme.space8),
                  Expanded(
                    child: Text(
                      message!,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        color: danger,
                      ),
                    ),
                  ),
                  if (onDismiss != null) ...[
                    const SizedBox(width: AppTheme.space8),
                    GestureDetector(
                      onTap: onDismiss,
                      child: Icon(
                        CupertinoIcons.xmark_circle_fill,
                        size: 18,
                        color: danger.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
