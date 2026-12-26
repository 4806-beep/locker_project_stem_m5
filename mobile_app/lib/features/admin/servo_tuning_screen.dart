import 'package:flutter/material.dart';
import '../../core/graphics/app_vector_icon.dart';
import '../../core/l10n/thai_copy.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_header.dart';
import '../../domain/repositories/locker_repository.dart';

class ServoTuningScreen extends StatefulWidget {
  const ServoTuningScreen({super.key, required this.repository});

  final LockerRepository repository;

  @override
  State<ServoTuningScreen> createState() => _ServoTuningScreenState();
}

class _ServoTuningScreenState extends State<ServoTuningScreen> {
  static const int minPulseUs = 500;
  static const int maxPulseUs = 2500;
  static const int minDurationMs = 1;
  static const int maxDurationMs = 3000;

  bool _hornRemovedConfirmed = false;
  int _selectedLockerId = 1;
  int _pulseUs = 1700;
  int _durationMs = 350;
  bool _sending = false;
  String? _statusMsg;
  bool _statusIsError = false;

  Future<void> _sendPulse(int lockerId, int pulseUs, int durationMs, String label) async {
    if (_sending) return;
    final safePulse = pulseUs.clamp(minPulseUs, maxPulseUs);
    final safeDuration = durationMs.clamp(minDurationMs, maxDurationMs);
    setState(() {
      _sending = true;
      _statusMsg = null;
      _statusIsError = false;
    });
    try {
      await widget.repository.testServoPulse(lockerId, safePulse, safeDuration);
      if (!mounted) return;
      setState(() {
        _statusMsg = 'ตู้ที่ $lockerId • $label ($safePulse µs / $safeDuration ms)';
        _statusIsError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMsg = 'ส่งคำสั่งไม่สำเร็จ';
        _statusIsError = true;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _emergencyStop() async {
    setState(() {
      _statusMsg = null;
      _statusIsError = false;
    });
    try {
      await widget.repository.emergencyStopServos();
      if (!mounted) return;
      setState(() {
        _statusMsg = 'หยุดเซอร์โวทั้ง 2 ตัวแล้ว';
        _statusIsError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMsg = 'หยุดฉุกเฉินไม่สำเร็จ';
        _statusIsError = true;
      });
    }
  }

  Widget _buildPresetCard(int lockerId) {
    final enabled = _hornRemovedConfirmed && !_sending;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ตู้ที่ $lockerId',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: Key('servo_test_l${lockerId}_lock'),
                    onPressed: enabled
                        ? () => _sendPulse(lockerId, 1700, 350, 'ล็อค')
                        : null,
                    child: const Text('หมุนล็อค'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: OutlinedButton(
                    key: Key('servo_test_l${lockerId}_unlock'),
                    onPressed: enabled
                        ? () => _sendPulse(lockerId, 1300, 350, 'ปลดล็อค')
                        : null,
                    child: const Text('หมุนปลดล็อค'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomCalibrationCard() {
    final enabled = _hornRemovedConfirmed && !_sending;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ปรับจูนเฉพาะจุด',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                for (final id in const [1, 2]) ...[
                  if (id == 2) const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      key: Key('servo_select_$id'),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                      onTap: () => setState(() => _selectedLockerId = id),
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _selectedLockerId == id
                              ? AppColors.ink
                              : AppColors.canvas,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                          border: Border.all(
                            color: _selectedLockerId == id
                                ? AppColors.ink
                                : AppColors.border,
                          ),
                        ),
                        child: Text(
                          'ตู้ที่ $id',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: _selectedLockerId == id
                                    ? Colors.white
                                    : AppColors.inkMuted,
                              ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('สัญญาณ', style: Theme.of(context).textTheme.bodyMedium),
                Text(
                  '$_pulseUs µs',
                  style: AppTypography.tabular(Theme.of(context).textTheme.labelLarge!),
                ),
              ],
            ),
            Slider(
              key: const Key('servo_pulse_slider'),
              min: minPulseUs.toDouble(),
              max: maxPulseUs.toDouble(),
              divisions: 40,
              value: _pulseUs.toDouble(),
              onChanged: enabled
                  ? (v) => setState(() => _pulseUs = v.round())
                  : null,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('ระยะเวลา', style: Theme.of(context).textTheme.bodyMedium),
                Text(
                  '$_durationMs ms',
                  style: AppTypography.tabular(Theme.of(context).textTheme.labelLarge!),
                ),
              ],
            ),
            Slider(
              key: const Key('servo_duration_slider'),
              min: minDurationMs.toDouble(),
              max: maxDurationMs.toDouble(),
              divisions: 30,
              value: _durationMs.toDouble(),
              onChanged: enabled
                  ? (v) => setState(() => _durationMs = v.round())
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              key: const Key('servo_test_custom'),
              onPressed: enabled
                  ? () => _sendPulse(
                        _selectedLockerId,
                        _pulseUs,
                        _durationMs,
                        'กำหนดเอง',
                      )
                  : null,
              child: Text('ทดสอบตู้ที่ $_selectedLockerId'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppHeader(title: ThaiCopy.servoTuningTitle, showBack: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.alertSurface,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.alertBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const AppVectorIcon(
                          AppGlyph.alertTriangle,
                          size: 20,
                          color: AppColors.alertPrimary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            ThaiCopy.servoSafetyBanner,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: AppColors.alertInk,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Card(
                    child: InkWell(
                      key: const Key('servo_horn_ack'),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      onTap: () => setState(
                        () => _hornRemovedConfirmed = !_hornRemovedConfirmed,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: _hornRemovedConfirmed
                                      ? AppColors.brand
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _hornRemovedConfirmed
                                        ? AppColors.brand
                                        : AppColors.border,
                                    width: 1.6,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: _hornRemovedConfirmed
                                    ? const AppVectorIcon(
                                        AppGlyph.check,
                                        size: 14,
                                        color: Colors.white,
                                        strokeWidth: 2.5,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  ThaiCopy.servoAckCheckbox,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _buildPresetCard(1),
                  const SizedBox(height: AppSpacing.md),
                  _buildPresetCard(2),
                  const SizedBox(height: AppSpacing.md),
                  _buildCustomCalibrationCard(),
                  if (_statusMsg != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _statusMsg!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: _statusIsError
                                ? AppColors.alertInk
                                : AppColors.openInk,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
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
                child: FilledButton(
                  key: const Key('servo_emergency_stop'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.alertPrimary,
                    minimumSize: const Size(
                      double.infinity,
                      AppSpacing.primaryCtaHeight,
                    ),
                  ),
                  onPressed: _emergencyStop,
                  child: const Text(ThaiCopy.servoEmergencyStop),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
