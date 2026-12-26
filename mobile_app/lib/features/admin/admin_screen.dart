import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/confirm_action_dialog.dart';
import '../../core/widgets/step_progress_bar.dart';
import '../../domain/models/unlock_command.dart';
import '../../domain/repositories/locker_repository.dart';
import 'servo_tuning_screen.dart';
import 'user_management_screen.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.repository});

  final LockerRepository repository;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  UnlockCommandState _cmd = UnlockCommandState.idle;
  StreamSubscription<UnlockCommandState>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _unlockAll() async {
    final ok = await ConfirmActionDialog.show(
      context,
      title: ThaiCopy.unlockAll,
      message: 'ปลดล็อคตู้ทั้ง 2 ช่องพร้อมกัน?',
      confirmLabel: ThaiCopy.unlockAll,
      isDestructive: true,
      glyph: AppGlyph.alertTriangle,
    );
    if (!ok || !mounted) return;
    _sub?.cancel();
    _sub = widget.repository.unlockAllLockers().listen(
      (st) {
        if (mounted) setState(() => _cmd = st);
      },
      onError: (_, _) {
        if (mounted) {
          setState(
            () => _cmd = const UnlockCommandState(
              phase: CommandPhase.failed,
              progress: 0.0,
              message: ThaiCopy.cmdFailed,
            ),
          );
        }
      },
    );
  }

  Future<void> _clearLockout() async {
    final ok = await ConfirmActionDialog.show(
      context,
      title: ThaiCopy.clearLockout,
      message: 'ยกเลิกการระงับกดรหัสทันที?',
      confirmLabel: ThaiCopy.confirm,
      glyph: AppGlyph.shield,
    );
    if (!ok || !mounted) return;
    _sub?.cancel();
    _sub = widget.repository.clearKeypadLockout().listen(
      (st) {
        if (mounted) setState(() => _cmd = st);
      },
      onError: (_, _) {
        if (mounted) {
          setState(
            () => _cmd = const UnlockCommandState(
              phase: CommandPhase.failed,
              progress: 0.0,
              message: ThaiCopy.cmdFailed,
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _cmd.phase == CommandPhase.sending ||
        _cmd.phase == CommandPhase.waitingAck;

    return Column(
      children: [
        const AppHeader(
          title: 'ผู้ดูแลระบบ',
          leadingGlyph: AppGlyph.shieldLock,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (_cmd.phase != CommandPhase.idle) ...[
                StepProgressBar(command: _cmd),
                const SizedBox(height: AppSpacing.md),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'คำสั่งด่วน',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton(
                        key: const Key('admin_unlock_all'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.alertPrimary,
                          minimumSize: const Size(double.infinity, 52),
                        ),
                        onPressed: busy ? null : _unlockAll,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppVectorIcon(
                              AppGlyph.openArrow,
                              size: 19,
                              color: Colors.white,
                            ),
                            SizedBox(width: 8),
                            Text(ThaiCopy.unlockAll),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton(
                        key: const Key('admin_clear_lockout'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                          side: const BorderSide(color: AppColors.ink, width: 1.2),
                        ),
                        onPressed: busy ? null : _clearLockout,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppVectorIcon(
                              AppGlyph.shield,
                              size: 18,
                              color: AppColors.brand,
                            ),
                            SizedBox(width: 8),
                            Text(ThaiCopy.clearLockout),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _AdminNavCard(
                key: const Key('admin_open_user_mgmt'),
                glyph: AppGlyph.users,
                title: ThaiCopy.userMgmtTitle,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          UserManagementScreen(repository: widget.repository),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _AdminNavCard(
                key: const Key('admin_open_servo_tuning'),
                glyph: AppGlyph.wrench,
                title: ThaiCopy.servoTuningTitle,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ServoTuningScreen(repository: widget.repository),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AdminNavCard extends StatelessWidget {
  const _AdminNavCard({
    super.key,
    required this.glyph,
    required this.title,
    required this.onTap,
  });

  final AppGlyph glyph;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.brandSoft,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  alignment: Alignment.center,
                  child: AppVectorIcon(
                    glyph,
                    size: 22,
                    color: AppColors.ink,
                    accentColor: AppColors.brand,
                    duotone: true,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const AppVectorIcon(
                  AppGlyph.chevronRight,
                  size: 20,
                  color: AppColors.inkSubtle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
