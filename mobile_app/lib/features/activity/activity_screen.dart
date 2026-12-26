import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/graphics/kubai_emblem_badge.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_header.dart';
import '../../domain/models/activity_event.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/repositories/locker_repository.dart';

enum _ActivityFilter { all, openClose, alerts }

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({
    super.key,
    required this.user,
    required this.repository,
  });

  final UserProfile user;
  final LockerRepository repository;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late Stream<List<ActivityEvent>> _activityStream;
  _ActivityFilter _filter = _ActivityFilter.all;

  @override
  void initState() {
    super.initState();
    _activityStream = widget.repository.watchActivity(widget.user);
  }

  @override
  void didUpdateWidget(covariant ActivityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id ||
        oldWidget.repository != widget.repository) {
      _activityStream = widget.repository.watchActivity(widget.user);
    }
  }

  String _formatTime(DateTime t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  AppGlyph _glyphForEvent(ActivityEvent e) {
    if (e.category == ActivityCategory.alert) return AppGlyph.alertTriangle;
    final lower = e.title;
    if (lower.contains('ปลดล็อค') || lower.contains('เปิด')) {
      return AppGlyph.openArrow;
    }
    if (lower.contains('รหัส')) return AppGlyph.keyRound;
    return AppGlyph.lockClosed;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ActivityEvent>>(
      stream: _activityStream,
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <ActivityEvent>[];
        final items = switch (_filter) {
          _ActivityFilter.all => all,
          _ActivityFilter.openClose =>
            all.where((e) => e.category == ActivityCategory.openClose).toList(),
          _ActivityFilter.alerts =>
            all.where((e) => e.category == ActivityCategory.alert).toList(),
        };

        return Column(
          children: [
            const AppHeader(title: ThaiCopy.navActivity),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  _FilterPill(
                    label: ThaiCopy.filterAll,
                    selected: _filter == _ActivityFilter.all,
                    onTap: () => setState(() => _filter = _ActivityFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _FilterPill(
                    label: ThaiCopy.filterOpenClose,
                    selected: _filter == _ActivityFilter.openClose,
                    onTap: () => setState(() => _filter = _ActivityFilter.openClose),
                  ),
                  const SizedBox(width: 8),
                  _FilterPill(
                    label: ThaiCopy.filterAlerts,
                    selected: _filter == _ActivityFilter.alerts,
                    onTap: () => setState(() => _filter = _ActivityFilter.alerts),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const KubaiEmblemBadge(
                              glyph: AppGlyph.navHistory,
                              size: 56,
                              iconSize: 26,
                              tinted: true,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              ThaiCopy.activityEmpty,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.inkSubtle,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final e = items[index];
                        final isAlert = e.category == ActivityCategory.alert;
                        final glyph = _glyphForEvent(e);
                        final isOpenOrPin = glyph == AppGlyph.openArrow || glyph == AppGlyph.keyRound;

                        return Card(
                          color: isAlert ? AppColors.alertSurface : AppColors.card,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            side: BorderSide(
                              color: isAlert ? AppColors.alertBorder : AppColors.border,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.md,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isAlert
                                        ? AppColors.card
                                        : isOpenOrPin
                                            ? AppColors.brandSoft
                                            : AppColors.surfaceSubtle,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: AppVectorIcon(
                                    glyph,
                                    size: 19,
                                    color: isAlert ? AppColors.alertPrimary : AppColors.ink,
                                    accentColor: AppColors.brand,
                                    duotone: !isAlert,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              color: isAlert
                                                  ? AppColors.alertInk
                                                  : AppColors.ink,
                                            ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (isAlert && e.nextStep != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          e.nextStep!,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium
                                              ?.copyWith(
                                                color: AppColors.alertInk,
                                                fontWeight: FontWeight.w400,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isAlert
                                            ? AppColors.card
                                            : AppColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusPill,
                                        ),
                                      ),
                                      child: Text(
                                        e.lockerId != null ? 'ตู้ที่ ${e.lockerId}' : 'ระบบ',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: isAlert
                                                  ? AppColors.alertInk
                                                  : AppColors.ink,
                                              fontSize: 12,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatTime(e.timestamp),
                                      style: AppTypography.tabular(
                                        Theme.of(context)
                                            .textTheme
                                            .labelMedium!
                                            .copyWith(
                                              color: isAlert
                                                  ? AppColors.alertPrimary
                                                  : AppColors.inkSubtle,
                                              fontWeight: FontWeight.w500,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : AppColors.card,
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              border: Border.all(
                color: selected ? AppColors.ink : AppColors.border,
              ),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? Colors.white : AppColors.inkMuted,
                  ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
