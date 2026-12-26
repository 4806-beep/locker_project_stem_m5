import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Accessible minimalist toggle row (>= 56dp height) with Emerald Green active pill switch.
/// Supports row tap, pill tap, horizontal swipe/drag on the switch, keyboard Space/Enter,
/// and Web pointer hover/focus feedback.
class AppToggleRow extends StatefulWidget {
  const AppToggleRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  State<AppToggleRow> createState() => _AppToggleRowState();
}

class _AppToggleRowState extends State<AppToggleRow> {
  bool _hovered = false;
  bool _focused = false;
  double _dragDelta = 0;

  void _toggle() {
    if (!widget.enabled) return;
    widget.onChanged(!widget.value);
  }

  void _setExplicit(bool next) {
    if (!widget.enabled || next == widget.value) return;
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final trackColor = !widget.enabled
        ? const Color(0xFFE5EAE7)
        : widget.value
            ? (_hovered ? AppColors.brandPressed : AppColors.brand)
            : (_hovered ? const Color(0xFFC2CEC8) : const Color(0xFFD5DDD8));

    return Semantics(
      toggled: widget.value,
      enabled: widget.enabled,
      label: widget.title,
      child: InkWell(
        onTap: widget.enabled ? _toggle : null,
        onHover: (v) => setState(() => _hovered = v),
        onFocusChange: (v) => setState(() => _focused = v),
        mouseCursor: widget.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        hoverColor: AppColors.brandSoft.withValues(alpha: 0.45),
        focusColor: AppColors.brandSoft.withValues(alpha: 0.7),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: widget.enabled
                                  ? AppColors.ink
                                  : AppColors.inkSubtle,
                            ),
                      ),
                      if (widget.subtitle != null &&
                          widget.subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitle!,
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: AppColors.inkSubtle,
                                    fontWeight: FontWeight.w400,
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.enabled ? _toggle : null,
                  onHorizontalDragStart: (_) => _dragDelta = 0,
                  onHorizontalDragUpdate: (details) {
                    _dragDelta += details.delta.dx;
                  },
                  onHorizontalDragEnd: (details) {
                    if (!widget.enabled) return;
                    final velocity = details.primaryVelocity ?? 0;
                    if (_dragDelta > 6 || velocity > 120) {
                      _setExplicit(true);
                    } else if (_dragDelta < -6 || velocity < -120) {
                      _setExplicit(false);
                    }
                    _dragDelta = 0;
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    width: 52,
                    height: 30,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: trackColor,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                      border: _focused
                          ? Border.all(color: AppColors.ink, width: 1.5)
                          : null,
                    ),
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      alignment: widget.value
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.ink.withValues(alpha: 0.14),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
