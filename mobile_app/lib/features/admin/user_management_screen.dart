import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_header.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/repositories/locker_repository.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key, required this.repository});

  final LockerRepository repository;

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  List<UserProfile> _users = const <UserProfile>[];
  bool _loading = true;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final list = await widget.repository.listManagedUsers();
      if (!mounted) return;
      setState(() {
        _users = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = 'โหลดรายชื่อไม่สำเร็จ';
      });
    }
  }

  Future<void> _editUser(UserProfile target) async {
    var role = target.role;
    int? lockerId = target.assignedLockerId;
    var active = target.isActive;
    bool saving = false;
    String? dialogError;

    final updated = await showDialog<UserProfile>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: AppColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            side: const BorderSide(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    target.displayName.isNotEmpty ? target.displayName : target.email,
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  Text(
                    target.email,
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                          color: AppColors.inkSubtle,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _ChoiceTile(
                    key: const Key('assign_role_user'),
                    label: 'รอกำหนดตู้',
                    selected: role == UserRole.user,
                    onTap: () => setDialogState(() {
                      role = UserRole.user;
                      lockerId = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  _ChoiceTile(
                    key: const Key('assign_role_locker1'),
                    label: 'เจ้าของตู้ที่ 1',
                    selected: role == UserRole.owner && lockerId == 1,
                    onTap: () => setDialogState(() {
                      role = UserRole.owner;
                      lockerId = 1;
                    }),
                  ),
                  const SizedBox(height: 8),
                  _ChoiceTile(
                    key: const Key('assign_role_locker2'),
                    label: 'เจ้าของตู้ที่ 2',
                    selected: role == UserRole.owner && lockerId == 2,
                    onTap: () => setDialogState(() {
                      role = UserRole.owner;
                      lockerId = 2;
                    }),
                  ),
                  const SizedBox(height: 8),
                  _ChoiceTile(
                    key: const Key('assign_role_admin'),
                    label: 'ผู้ดูแลระบบ',
                    selected: role == UserRole.admin,
                    onTap: () => setDialogState(() {
                      role = UserRole.admin;
                      lockerId = null;
                    }),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  InkWell(
                    key: const Key('assign_toggle_active'),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    onTap: () => setDialogState(() => active = !active),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'สถานะบัญชี',
                                  style: Theme.of(ctx).textTheme.bodyLarge,
                                ),
                                Text(
                                  active ? 'เปิดใช้งาน' : 'ระงับ',
                                  style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                                        color: active
                                            ? AppColors.brandPressed
                                            : AppColors.alertPrimary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            width: 48,
                            height: 28,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.brand
                                  : AppColors.alertPrimary.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusPill,
                              ),
                            ),
                            child: AnimatedAlign(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              alignment: active
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      dialogError!,
                      style: Theme.of(ctx)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: AppColors.alertInk),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                          child: const Text(ThaiCopy.cancel),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: FilledButton(
                          key: const Key('assign_save'),
                          onPressed: saving
                              ? null
                              : () async {
                                  setDialogState(() {
                                    saving = true;
                                    dialogError = null;
                                  });
                                  try {
                                    final saved =
                                        await widget.repository.updateManagedUser(
                                      userId: target.id,
                                      role: role,
                                      assignedLockerId: lockerId,
                                      isActive: active,
                                    );
                                    if (ctx.mounted) Navigator.of(ctx).pop(saved);
                                  } catch (_) {
                                    if (ctx.mounted) {
                                      setDialogState(() {
                                        saving = false;
                                        dialogError = 'บันทึกไม่สำเร็จ';
                                      });
                                    }
                                  }
                                },
                          child: Text(saving ? 'กำลังบันทึก...' : ThaiCopy.save),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _users = _users.map((u) => u.id == updated.id ? updated : u).toList();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppHeader(
              title: ThaiCopy.userMgmtTitle,
              showBack: true,
              trailing: IconButton(
                onPressed: _load,
                tooltip: ThaiCopy.refreshStatus,
                icon: const AppVectorIcon(
                  AppGlyph.refresh,
                  size: 20,
                  color: AppColors.ink,
                  duotone: true,
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorText != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_errorText!),
                                const SizedBox(height: AppSpacing.md),
                                OutlinedButton(
                                  onPressed: _load,
                                  child: const Text(ThaiCopy.retry),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          itemCount: _users.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final u = _users[index];
                            final badgeColor = !u.isActive
                                ? AppColors.alertSurface
                                : u.isAdmin
                                    ? AppColors.ink
                                    : u.isOwner
                                        ? AppColors.brandSoft
                                        : AppColors.waitSurface;
                            final badgeInk = !u.isActive
                                ? AppColors.alertInk
                                : u.isAdmin
                                    ? Colors.white
                                    : u.isOwner
                                        ? AppColors.brandPressed
                                        : AppColors.waitInk;

                            return Card(
                              child: InkWell(
                                key: Key('manage_user_${u.email}'),
                                borderRadius:
                                    BorderRadius.circular(AppSpacing.radiusLg),
                                onTap: () => _editUser(u),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              u.displayName.isNotEmpty
                                                  ? u.displayName
                                                  : u.email,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              u.email,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium
                                                  ?.copyWith(
                                                    color: AppColors.inkSubtle,
                                                  ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: badgeColor,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  AppSpacing.radiusPill,
                                                ),
                                              ),
                                              child: Text(
                                                u.isActive
                                                    ? ThaiCopy.roleLabel(
                                                        u.isAdmin,
                                                        u.assignedLockerId,
                                                      )
                                                    : 'ระงับ',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelMedium
                                                    ?.copyWith(color: badgeInk),
                                              ),
                                            ),
                                          ],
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
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandSoft : AppColors.canvas,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: selected ? AppColors.brand : AppColors.border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: selected ? AppColors.brandPressed : AppColors.ink,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
              ),
            ),
            if (selected)
              const AppVectorIcon(
                AppGlyph.check,
                size: 18,
                color: AppColors.brand,
              ),
          ],
        ),
      ),
    );
  }
}
