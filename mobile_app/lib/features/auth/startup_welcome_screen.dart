import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/graphics/smart_locker_app_icon.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Clean initial welcome screen rendered on launch while verifying database
/// readiness and persisted session state without showing loading detail text.
class StartupWelcomeScreen extends StatefulWidget {
  const StartupWelcomeScreen({
    super.key,
    required this.hasError,
    required this.onRetry,
  });

  final bool hasError;
  final VoidCallback onRetry;

  @override
  State<StartupWelcomeScreen> createState() => _StartupWelcomeScreenState();
}

class _StartupWelcomeScreenState extends State<StartupWelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (!widget.hasError) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant StartupWelcomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hasError && _ctrl.isAnimating) {
      _ctrl.stop();
    } else if (!widget.hasError && !_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.xxl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ExcludeSemantics(
                    child: SmartLockerAppIcon(size: 88),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandSoft,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                      border: Border.all(color: AppColors.brandBorder),
                    ),
                    child: Text(
                      ThaiCopy.welcomeBadge,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppColors.brandPressed,
                          ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    ThaiCopy.appTitle,
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    ThaiCopy.welcomeSubtitle,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.inkSubtle,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  if (widget.hasError) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.alertSurface,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(color: AppColors.alertBorder),
                      ),
                      child: Row(
                        children: [
                          const AppVectorIcon(
                            AppGlyph.alertTriangle,
                            size: 18,
                            color: AppColors.alertPrimary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ThaiCopy.loginNetworkError,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.alertInk,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      key: const Key('startup_retry_button'),
                      onPressed: widget.onRetry,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppVectorIcon(
                            AppGlyph.refresh,
                            size: 18,
                            color: Colors.white,
                          ),
                          SizedBox(width: 8),
                          Text(ThaiCopy.retry),
                        ],
                      ),
                    ),
                  ] else
                    Semantics(
                      label: ThaiCopy.welcomeBadge,
                      child: SizedBox(
                        width: 140,
                        height: 4,
                        child: AnimatedBuilder(
                          animation: _ctrl,
                          builder: (context, _) => CustomPaint(
                            painter: _MinimalSweepLoaderPainter(_ctrl.value),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MinimalSweepLoaderPainter extends CustomPainter {
  _MinimalSweepLoaderPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(track, Paint()..color = AppColors.border);

    final segmentW = size.width * 0.42;
    final left = (size.width + segmentW) * progress - segmentW;
    final clampedLeft = left.clamp(0.0, size.width);
    final clampedRight = (left + segmentW).clamp(0.0, size.width);
    if (clampedRight > clampedLeft) {
      final bar = RRect.fromRectAndRadius(
        Rect.fromLTRB(clampedLeft, 0, clampedRight, size.height),
        Radius.circular(size.height / 2),
      );
      canvas.drawRRect(bar, Paint()..color = AppColors.brand);
    }
  }

  @override
  bool shouldRepaint(covariant _MinimalSweepLoaderPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
