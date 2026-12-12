import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/date_utils.dart';
import '../../services/settings_controller.dart';
import '../../state/app_state.dart';

/// Voice-first interface designed for visually impaired or low-vision users.
/// Shows large, high-contrast buttons with TTS for every action.
class VoiceModeScreen extends StatefulWidget {
  const VoiceModeScreen({super.key});

  @override
  State<VoiceModeScreen> createState() => _VoiceModeScreenState();
}

class _VoiceModeScreenState extends State<VoiceModeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  bool _isSpeaking = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    // Auto-announce the current status
    WidgetsBinding.instance.addPostFrameCallback((_) => _announceStatus());
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _speak(String text) {
    final appState = context.read<AppState>();
    final settings = context.read<SettingsController>();
    setState(() => _isSpeaking = true);
    appState.voice.speak(text, settings.settings.locale).then((_) {
      if (mounted) setState(() => _isSpeaking = false);
    });
  }

  void _announceStatus() {
    final appState = context.read<AppState>();
    final settings = context.read<SettingsController>();
    final l10n = AppLocalizations.of(context);

    if (appState.loading) return;

    final next = appState.nextDose;

    if (next == null) {
      _speak(l10n.homeNoMoreToday);
    } else {
      final name = next.medicine.name;
      final dose = next.medicine.doseLabel;
      final time = AppDateUtils.timeLabel(
        next.dose.scheduledAt,
        settings.settings.locale,
      );
      _speak('${l10n.alarmTitle} $name, $dose, scheduled for $time');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final appState = context.watch<AppState>();
    final settings = context.watch<SettingsController>();
    final locale = settings.settings.locale;

    final next = appState.nextDose;
    final stats = appState.todayStats;

    const bg = Color(0xFF0B1A1F);
    const teal = Color(0xFF74D3C9);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white, size: 28),
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close_rounded),
        ),
        title: Text(
          l10n.qaVoiceMode,
          style: theme.textTheme.titleLarge?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    const SizedBox(height: 8),

                    // Status indicator
                    ScaleTransition(
                      scale: CurvedAnimation(
                        parent: _pulseController,
                        curve: Curves.easeInOut,
                      ),
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: _isSpeaking
                              ? theme.colorScheme.primary.withValues(alpha: 0.3)
                              : Colors.white.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _isSpeaking
                                ? theme.colorScheme.primary
                                : Colors.white.withValues(alpha: 0.3),
                            width: 3,
                          ),
                        ),
                        child: Icon(
                          _isSpeaking
                              ? Icons.volume_up_rounded
                              : Icons.mic_rounded,
                          size: 40,
                          color: Colors.white,
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Current status text
                    Text(
                      _isSpeaking ? 'Speaking...' : l10n.speakReminder,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const Spacer(flex: 1),

                    // Next dose info card
                    if (next != null)
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        padding: const EdgeInsets.all(24),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              AppDateUtils.timeLabel(
                                next.dose.scheduledAt,
                                locale,
                              ),
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: teal,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              next.medicine.name,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              next.medicine.doseLabel,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const Spacer(flex: 2),

                    // Big action buttons
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        children: [
                          // TAKE button
                          if (next != null)
                            _VoiceButton(
                              label: l10n.homeMarkAsTaken,
                              icon: Icons.check_circle_rounded,
                              background: const Color(0xFF2E9E57),
                              foreground: Colors.white,
                              onTap: () async {
                                _speak(
                                  'Marking ${next.medicine.name} as taken',
                                );
                                await appState.markTaken(next);
                                if (mounted) {
                                  await Future.delayed(
                                    const Duration(seconds: 1),
                                  );
                                  _announceStatus();
                                }
                              },
                            ),

                          const SizedBox(height: 16),

                          // SKIP button
                          if (next != null)
                            _VoiceButton(
                              label: l10n.alarmLater,
                              icon: Icons.skip_next_rounded,
                              background: Colors.white.withValues(alpha: 0.14),
                              foreground: Colors.white,
                              onTap: () async {
                                _speak('Skipping ${next.medicine.name}');
                                await appState.markSkipped(next);
                                if (mounted) {
                                  await Future.delayed(
                                    const Duration(seconds: 1),
                                  );
                                  _announceStatus();
                                }
                              },
                            ),

                          const SizedBox(height: 16),

                          // REPEAT button
                          _VoiceButton(
                            label: l10n.speakReminder,
                            icon: Icons.volume_up_rounded,
                            background: teal,
                            foreground: const Color(0xFF00363A),
                            onTap: _announceStatus,
                          ),
                        ],
                      ),
                    ),

                    const Spacer(flex: 1),

                    // Today's progress
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _ProgressStat(
                            value: '${stats.taken}',
                            label: l10n.homeTaken,
                            color: theme.successColor,
                          ),
                          _ProgressStat(
                            value: '${stats.pending}',
                            label: l10n.homeRemaining,
                            color: Colors.white,
                          ),
                          if (stats.missed > 0)
                            _ProgressStat(
                              value: '${stats.missed}',
                              label: l10n.homeMissed,
                              color: theme.missedColor,
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceButton extends StatelessWidget {
  const _VoiceButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      height: 76,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 30),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          textStyle: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _ProgressStat extends StatelessWidget {
  const _ProgressStat({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }
}
