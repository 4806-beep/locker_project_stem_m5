import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/confirm_action_dialog.dart';
import '../../core/widgets/esp_online_pill.dart';
import '../../core/widgets/step_progress_bar.dart';
import '../../domain/models/locker_unit.dart';
import '../../domain/models/unlock_command.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/repositories/locker_repository.dart';
import 'widgets/locker_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.user,
    required this.repository,
  });

  final UserProfile user;
  final LockerRepository repository;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Stream<List<LockerUnit>> _lockersStream;
  UnlockCommandState _cmd = UnlockCommandState.idle;
  StreamSubscription<UnlockCommandState>? _cmdSub;
  bool _lastCmdWasPin = true;
  (int lockerId, String otp)? _locallyExpiredPin;

  @override
  void initState() {
    super.initState();
    _lockersStream = widget.repository.watchLockers(widget.user);
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id ||
        oldWidget.repository != widget.repository) {
      _lockersStream = widget.repository.watchLockers(widget.user);
    }
  }

  @override
  void dispose() {
    _cmdSub?.cancel();
    super.dispose();
  }

  void _listenCommand(int lockerId, Stream<UnlockCommandState> stream) {
    _cmdSub?.cancel();
    _cmdSub = stream.listen(
      (st) {
        if (!mounted) return;
        setState(() {
          _cmd = st;
          if (_lastCmdWasPin && st.phase == CommandPhase.succeeded) {
            _locallyExpiredPin = null;
          }
        });
      },
      onError: (_, _) {
        if (!mounted) return;
        setState(
          () => _cmd = UnlockCommandState(
            phase: CommandPhase.failed,
            progress: _cmd.progress,
            message: ThaiCopy.cmdFailed,
            lockerId: lockerId,
          ),
        );
      },
    );
  }

  void _runGeneratePin(int lockerId) {
    _lastCmdWasPin = true;
    _listenCommand(lockerId, widget.repository.generateUnlockPin(lockerId));
  }

  Future<void> _confirmAndUnlockAdmin(LockerUnit locker) async {
    final ok = await ConfirmActionDialog.show(
      context,
      title: ThaiCopy.unlockConfirmTitle,
      message: 'ปลดล็อค${locker.label}จากระยะไกล?',
      confirmLabel: ThaiCopy.unlockLocker,
      glyph: AppGlyph.openArrow,
    );
    if (!ok || !mounted) return;
    _runAdminUnlock(locker.id);
  }

  void _runAdminUnlock(int lockerId) {
    _lastCmdWasPin = false;
    _listenCommand(lockerId, widget.repository.unlockLocker(lockerId));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<LockerUnit>>(
      stream: _lockersStream,
      builder: (context, snapshot) {
        final lockers = snapshot.data ?? const <LockerUnit>[];
        final first = lockers.isNotEmpty ? lockers.first : null;
        final isOwnerSingle = !widget.user.isAdmin && first != null;
        final busy = _cmd.phase == CommandPhase.sending ||
            _cmd.phase == CommandPhase.waitingAck;
        final firstHasLivePin = first != null &&
            first.hasValidOtp &&
            _locallyExpiredPin != (first.id, first.activeOtp);

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 780;

            Widget buildLockerCard(LockerUnit locker) {
              return LockerCard(
                locker: locker,
                busy: busy,
                onPinExpired: locker.activeOtp == null
                    ? null
                    : () {
                        if (mounted) {
                          setState(() {
                            _locallyExpiredPin = (locker.id, locker.activeOtp!);
                          });
                        }
                      },
                onGeneratePin: locker.status == LockerVisualStatus.locked &&
                        (widget.user.isAdmin ||
                            (locker.hasValidOtp &&
                                _locallyExpiredPin !=
                                    (locker.id, locker.activeOtp)))
                    ? () => _runGeneratePin(locker.id)
                    : null,
                action: widget.user.isAdmin
                    ? OutlinedButton(
                        key: Key('admin_unlock_${locker.id}'),
                        onPressed:
                            busy ? null : () => _confirmAndUnlockAdmin(locker),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AppVectorIcon(
                              AppGlyph.openArrow,
                              size: 18,
                              color: AppColors.ink,
                              duotone: true,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${ThaiCopy.unlockLocker} ${locker.id}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      )
                    : null,
              );
            }

            final ownerBottomAction = isOwnerSingle
                ? (first.status == LockerVisualStatus.locked
                    ? FilledButton(
                        key: const Key('owner_generate_pin_button'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(
                            double.infinity,
                            AppSpacing.primaryCtaHeight,
                          ),
                        ),
                        onPressed:
                            busy ? null : () => _runGeneratePin(first.id),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AppVectorIcon(
                              AppGlyph.keyRound,
                              size: 20,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                firstHasLivePin
                                    ? ThaiCopy.regeneratePinButton
                                    : ThaiCopy.generatePinButton,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const AppVectorIcon(
                            AppGlyph.doorOpen,
                            size: 18,
                            color: AppColors.openInk,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              ThaiCopy.pinWaitCloseHint,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w500,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ))
                : null;

            return Column(
              children: [
                AppHeader(
                  title: ThaiCopy.navDashboard,
                  trailing: first != null
                      ? EspOnlinePill(
                          isOnline: first.isOnline,
                          lastSeenAt: first.lastSeenAt,
                        )
                      : null,
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    children: [
                      if (isWide && lockers.isNotEmpty) ...[
                        _DashboardOverviewStrip(
                          user: widget.user,
                          lockers: lockers,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      if (_cmd.phase != CommandPhase.idle) ...[
                        StepProgressBar(
                          command: _cmd,
                          onRetry: _cmd.lockerId != null
                              ? () => _lastCmdWasPin
                                  ? _runGeneratePin(_cmd.lockerId!)
                                  : _runAdminUnlock(_cmd.lockerId!)
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (isWide && lockers.length > 1)
                        Row(
                          key: const Key('dashboard_wide_grid'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < lockers.length; i++) ...[
                              if (i > 0) const SizedBox(width: AppSpacing.lg),
                              Expanded(child: buildLockerCard(lockers[i])),
                            ],
                          ],
                        )
                      else
                        for (final locker in lockers) ...[
                          buildLockerCard(locker),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      if (isWide && ownerBottomAction != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: ownerBottomAction,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!isWide && ownerBottomAction != null)
                  Container(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.card,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: SafeArea(
                      top: false,
                      child: ownerBottomAction,
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _DashboardOverviewStrip extends StatelessWidget {
  const _DashboardOverviewStrip({
    required this.user,
    required this.lockers,
  });

  final UserProfile user;
  final List<LockerUnit> lockers;

  @override
  Widget build(BuildContext context) {
    final lockedCount =
        lockers.where((l) => l.status == LockerVisualStatus.locked).length;
    final onlineCount = lockers.where((l) => l.isOnline).length;
    final hasAlert =
        lockers.any((l) => l.status == LockerVisualStatus.tamper);

    return Container(
      key: const Key('dashboard_overview_strip'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(
          color: hasAlert ? AppColors.alertBorder : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: hasAlert ? AppColors.alertSurface : AppColors.brandSoft,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(
                color: hasAlert ? AppColors.alertBorder : AppColors.brandBorder,
              ),
            ),
            alignment: Alignment.center,
            child: AppVectorIcon(
              hasAlert ? AppGlyph.alertTriangle : AppGlyph.shieldLock,
              size: 22,
              color: hasAlert ? AppColors.alertPrimary : AppColors.ink,
              accentColor: AppColors.brand,
              duotone: !hasAlert,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName.isNotEmpty
                      ? 'สวัสดี, ${user.displayName}'
                      : ThaiCopy.appTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  hasAlert
                      ? 'ตรวจพบสถานะผิดปกติ กรุณาตรวจสอบตู้ล็อกเกอร์'
                      : 'สถานะระบบปกติ • พร้อมสร้างรหัสและควบคุมตู้แบบเรียลไทม์',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: hasAlert
                            ? AppColors.alertInk
                            : AppColors.inkSubtle,
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          _MetricPill(
            label: 'ล็อคอยู่',
            value: '$lockedCount/${lockers.length}',
            highlighted: lockedCount > 0,
          ),
          const SizedBox(width: AppSpacing.sm),
          _MetricPill(
            label: 'ออนไลน์',
            value: '$onlineCount/${lockers.length}',
            highlighted: onlineCount == lockers.length,
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.value,
    required this.highlighted,
  });

  final String label;
  final String value;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.brandSoft : AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: highlighted ? AppColors.brandBorder : AppColors.border,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelLarge!.copyWith(
                    color: highlighted
                        ? AppColors.brandPressed
                        : AppColors.inkMuted,
                  ),
            ),
          ),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.inkSubtle,
                  fontSize: 11,
                ),
          ),
        ],
      ),
    );
  }
}
