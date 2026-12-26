import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/graphics/kubai_emblem_badge.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/confirm_action_dialog.dart';
import '../../domain/models/user_profile.dart';

class PendingAssignmentScreen extends StatefulWidget {
  const PendingAssignmentScreen({
    super.key,
    required this.user,
    required this.onRefreshStatus,
    required this.onSignOut,
  });

  final UserProfile user;
  final Future<void> Function() onRefreshStatus;
  final VoidCallback onSignOut;

  @override
  State<PendingAssignmentScreen> createState() => _PendingAssignmentScreenState();
}

class _PendingAssignmentScreenState extends State<PendingAssignmentScreen> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await widget.onRefreshStatus();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _confirmSignOut() async {
    final ok = await ConfirmActionDialog.show(
      context,
      title: ThaiCopy.signOutConfirmTitle,
      message: ThaiCopy.signOutConfirmBody,
      confirmLabel: ThaiCopy.signOut,
      isDestructive: true,
      glyph: AppGlyph.logout,
    );
    if (ok) {
      widget.onSignOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Center(
                              child: KubaiEmblemBadge(
                                glyph: AppGlyph.clock,
                                size: 64,
                                iconSize: 32,
                                tinted: true,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              ThaiCopy.pendingTitle,
                              style: Theme.of(context).textTheme.headlineMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              ThaiCopy.pendingSubtitle,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.inkSubtle,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.brandSoft,
                                  borderRadius:
                                      BorderRadius.circular(AppSpacing.radiusPill),
                                  border: Border.all(color: AppColors.brandBorder),
                                ),
                                child: Text(
                                  ThaiCopy.pendingTip,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(color: AppColors.brandPressed),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: AppColors.canvas,
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: AppColors.card,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppColors.border),
                                    ),
                                    alignment: Alignment.center,
                                    child: const AppVectorIcon(
                                      AppGlyph.mail,
                                      size: 18,
                                      color: AppColors.ink,
                                      duotone: true,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (widget.user.displayName.isNotEmpty)
                                          Text(
                                            widget.user.displayName,
                                            style: Theme.of(context).textTheme.labelLarge,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        Text(
                                          widget.user.email,
                                          style: Theme.of(context).textTheme.bodyMedium,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      key: const Key('pending_refresh'),
                      onPressed: _refreshing ? null : _refresh,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(
                          double.infinity,
                          AppSpacing.primaryCtaHeight,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const AppVectorIcon(
                            AppGlyph.refresh,
                            size: 18,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _refreshing ? 'กำลังตรวจสอบ...' : ThaiCopy.refreshStatus,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      key: const Key('pending_sign_out'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          double.infinity,
                          AppSpacing.minTouchTarget,
                        ),
                        foregroundColor: AppColors.alertPrimary,
                      ),
                      onPressed: _confirmSignOut,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppVectorIcon(
                            AppGlyph.logout,
                            size: 18,
                            color: AppColors.alertPrimary,
                          ),
                          SizedBox(width: 6),
                          Text(ThaiCopy.signOut),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
