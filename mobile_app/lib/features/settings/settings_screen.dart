import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/app_toggle_row.dart';
import '../../core/widgets/confirm_action_dialog.dart';
import '../../domain/models/notification_prefs.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/repositories/locker_repository.dart';
import 'wifi_setup_guide_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.user,
    required this.repository,
    required this.onSignOut,
  });

  final UserProfile user;
  final LockerRepository repository;
  final VoidCallback onSignOut;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Stream<NotificationPrefs> _prefsStream;
  NotificationPrefs? _optimisticPrefs;
  NotificationPrefs? _lastStreamPrefs;
  int _pendingUpdateSeq = 0;

  @override
  void initState() {
    super.initState();
    _prefsStream = widget.repository.watchPrefs(widget.user);
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id ||
        oldWidget.repository != widget.repository) {
      _prefsStream = widget.repository.watchPrefs(widget.user);
      _optimisticPrefs = null;
      _lastStreamPrefs = null;
    }
  }

  Future<void> _updatePrefs(
    NotificationPrefs current,
    NotificationPrefs next,
  ) async {
    final seq = ++_pendingUpdateSeq;
    setState(() => _optimisticPrefs = next);
    try {
      await widget.repository.updatePrefs(widget.user, next);
    } catch (_) {
      if (!mounted) return;
      if (_pendingUpdateSeq == seq) {
        setState(() => _optimisticPrefs = current);
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('บันทึกการตั้งค่าไม่สำเร็จ')),
      );
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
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
    final user = widget.user;
    return StreamBuilder<NotificationPrefs>(
      stream: _prefsStream,
      builder: (context, snapshot) {
        final streamPrefs = snapshot.data;
        if (streamPrefs != null && streamPrefs != _lastStreamPrefs) {
          _lastStreamPrefs = streamPrefs;
          if (_optimisticPrefs == streamPrefs) {
            _optimisticPrefs = null;
          }
        }
        final prefs =
            _optimisticPrefs ?? streamPrefs ?? const NotificationPrefs();
        return Column(
          children: [
            const AppHeader(title: ThaiCopy.navSettings),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.brandSoft,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusMd),
                            ),
                            alignment: Alignment.center,
                            child: const AppVectorIcon(
                              AppGlyph.mail,
                              size: 21,
                              color: AppColors.ink,
                              accentColor: AppColors.brand,
                              duotone: true,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.displayName,
                                  style: Theme.of(context).textTheme.titleMedium,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  user.email,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        color: AppColors.inkSubtle,
                                      ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.ink,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusPill,
                              ),
                            ),
                            child: Text(
                              ThaiCopy.roleLabel(
                                user.isAdmin,
                                user.assignedLockerId,
                              ),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    ThaiCopy.notifSection,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppColors.inkSubtle,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        AppToggleRow(
                          key: const Key('toggle_push_enabled'),
                          title: ThaiCopy.notifPushToggle,
                          value: prefs.pushEnabled,
                          onChanged: (v) => _updatePrefs(
                            prefs,
                            prefs.copyWith(pushEnabled: v),
                          ),
                        ),
                        const Divider(height: 1),
                        AppToggleRow(
                          key: const Key('toggle_tamper_alerts'),
                          title: ThaiCopy.notifTamperToggle,
                          value: prefs.tamperAlerts,
                          onChanged: (v) => _updatePrefs(
                            prefs,
                            prefs.copyWith(tamperAlerts: v),
                          ),
                        ),
                        const Divider(height: 1),
                        AppToggleRow(
                          key: const Key('toggle_otp_lockscreen'),
                          title: ThaiCopy.notifOtpLockScreenToggle,
                          subtitle: prefs.showOtpOnLockScreen
                              ? 'แสดงรหัสชั่วคราว'
                              : ThaiCopy.notifOtpPrivacyPreview,
                          value: prefs.showOtpOnLockScreen,
                          onChanged: (v) => _updatePrefs(
                            prefs,
                            prefs.copyWith(showOtpOnLockScreen: v),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    child: InkWell(
                      key: const Key('open_wifi_guide'),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const WifiSetupGuideScreen(),
                          ),
                        );
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 60),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.md,
                          ),
                          child: Row(
                            children: [
                              const AppVectorIcon(
                                AppGlyph.wifiBars,
                                size: 21,
                                color: AppColors.ink,
                                accentColor: AppColors.brand,
                                duotone: true,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  ThaiCopy.wifiGuideTitle,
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
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  OutlinedButton(
                    key: const Key('settings_sign_out'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                      foregroundColor: AppColors.alertPrimary,
                      side: const BorderSide(color: AppColors.alertPrimary, width: 1.2),
                    ),
                    onPressed: () => _confirmSignOut(context),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppVectorIcon(
                          AppGlyph.logout,
                          size: 18,
                          color: AppColors.alertPrimary,
                        ),
                        SizedBox(width: 8),
                        Text(ThaiCopy.signOut),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
