import 'package:flutter/material.dart';
import '../../domain/models/user_profile.dart';
import '../graphics/app_vector_icon.dart';
import '../graphics/smart_locker_app_icon.dart';
import '../l10n/thai_copy.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_bottom_nav.dart';
import 'confirm_action_dialog.dart';

/// Responsive Web & Mobile application shell.
/// - Desktop Web (>= 960px): Formal White-Green-Black Left Sidebar + centered workspace (max 1040px).
/// - Tablet (600..959px): Centered workspace (max 720px) + bottom navigation.
/// - Mobile (< 600px): Compact mobile-first layout + bottom navigation.
class WebWorkspaceShell extends StatelessWidget {
  const WebWorkspaceShell({
    super.key,
    required this.user,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.onSignOut,
    required this.body,
  });

  static const double desktopBreakpoint = 960;
  static const double tabletBreakpoint = 600;

  final UserProfile user;
  final List<AppNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onSignOut;
  final Widget body;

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
      onSignOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= desktopBreakpoint) {
          return Scaffold(
            backgroundColor: AppColors.canvas,
            body: Row(
              children: [
                _DesktopSidebar(
                  user: user,
                  items: items,
                  currentIndex: currentIndex,
                  onTap: onTap,
                  onSignOut: () => _confirmSignOut(context),
                ),
                Expanded(
                  child: SafeArea(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1040),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xxl,
                            vertical: AppSpacing.md,
                          ),
                          child: body,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final isTablet = width >= tabletBreakpoint;
        return Scaffold(
          backgroundColor: AppColors.canvas,
          body: SafeArea(
            child: isTablet
                ? Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: body,
                    ),
                  )
                : body,
          ),
          bottomNavigationBar: isTablet
              ? Container(
                  decoration: const BoxDecoration(
                    color: AppColors.card,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: AppBottomNav(
                        items: items,
                        currentIndex: currentIndex,
                        onTap: onTap,
                      ),
                    ),
                  ),
                )
              : AppBottomNav(
                  items: items,
                  currentIndex: currentIndex,
                  onTap: onTap,
                ),
        );
      },
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.user,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.onSignOut,
  });

  final UserProfile user;
  final List<AppNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('web_desktop_sidebar'),
      width: 264,
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const ExcludeSemantics(
                    child: SmartLockerAppIcon(size: 40, elevated: false),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ThaiCopy.appTitle,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Web Console',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: AppColors.inkSubtle,
                                fontWeight: FontWeight.w500,
                                fontSize: 12,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'เมนูหลัก',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.inkSubtle,
                      fontSize: 12,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < items.length; i++) ...[
                _SidebarNavTile(
                  item: items[i],
                  selected: i == currentIndex,
                  onTap: () => onTap(i),
                ),
                const SizedBox(height: 6),
              ],
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.brandSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const AppVectorIcon(
                            AppGlyph.users,
                            size: 18,
                            color: AppColors.ink,
                            accentColor: AppColors.brand,
                            duotone: true,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName.isNotEmpty
                                    ? user.displayName
                                    : ThaiCopy.appTitle,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(fontSize: 14),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: user.isAdmin
                                      ? AppColors.ink
                                      : AppColors.brandSoft,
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
                                        color: user.isAdmin
                                            ? Colors.white
                                            : AppColors.brandPressed,
                                        fontSize: 11,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton(
                      key: const Key('sidebar_sign_out'),
                      onPressed: onSignOut,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 40),
                        foregroundColor: AppColors.alertPrimary,
                        side: const BorderSide(color: AppColors.alertBorder),
                        backgroundColor: AppColors.card,
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppVectorIcon(
                            AppGlyph.logout,
                            size: 16,
                            color: AppColors.alertPrimary,
                          ),
                          SizedBox(width: 6),
                          Text(
                            ThaiCopy.signOut,
                            style: TextStyle(fontSize: 13),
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
    );
  }
}

class _SidebarNavTile extends StatefulWidget {
  const _SidebarNavTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final AppNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SidebarNavTile> createState() => _SidebarNavTileState();
}

class _SidebarNavTileState extends State<_SidebarNavTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return Semantics(
      button: true,
      selected: selected,
      label: widget.item.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: widget.onTap,
        onHover: (v) => setState(() => _hovered = v),
        mouseCursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.brandSoft
                : _hovered
                    ? AppColors.surfaceSubtle
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: selected ? AppColors.brandBorder : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 3,
                height: selected ? 20 : 0,
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                ),
              ),
              SizedBox(width: selected ? 10 : 4),
              AppVectorIcon(
                widget.item.glyph,
                size: 20,
                color: selected ? AppColors.ink : AppColors.inkSubtle,
                accentColor: AppColors.brand,
                duotone: selected,
                strokeWidth: selected ? 2.1 : 1.85,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.item.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: selected
                            ? AppColors.brandPressed
                            : AppColors.inkMuted,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 14,
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
